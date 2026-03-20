# Change Patterns — Before/After Examples

Concrete before/after code examples for the most common brownfield changes in this project. All examples use the actual Task/User entities.

---

## Pattern 1: Adding a `priority` Field to an Existing Entity

Scenario: The `TaskEntity` originally had no `priority` field. We add it as an optional field with a default.

### 1a. Domain Entity — `src/domain/entities/task.entity.ts`

**Before:**
```typescript
export class TaskEntity {
  constructor(
    public readonly id: number,
    public userId: number,
    public title: string,
    private _status: TaskStatusEnum,
    public readonly createdAt: Date,
    public readonly updatedAt: Date,
    public description?: string,
    public dueDate?: Date,
  ) {}
}
```

**After:**
```typescript
export enum TaskPriorityEnum {
  Low = 1,
  Medium = 2,
  High = 3,
  Urgent = 4,
}

export class TaskEntity {
  constructor(
    public readonly id: number,
    public userId: number,
    public title: string,
    private _status: TaskStatusEnum,
    public priority: TaskPriorityEnum, // ← new field
    public readonly createdAt: Date,
    public readonly updatedAt: Date,
    public description?: string,
    public dueDate?: Date,
  ) {}
}
```

### 1b. Repository Interface — `src/domain/repositories/task.repository.interface.ts`

**Before:**
```typescript
export interface ISearchTasksParams {
  status?: TaskStatusEnum
  size?: number
}
```

**After:**
```typescript
export interface ISearchTasksParams {
  status?: TaskStatusEnum
  priority?: TaskPriorityEnum | TaskPriorityEnum[] // ← new filter param
  size?: number
}
```

### 1c. TypeORM Entity — `src/infrastructure/databases/postgresql/entities/task.entity.ts`

**Before:**
```typescript
@Entity('tasks')
export class Task {
  @PrimaryGeneratedColumn()
  id: number

  @Column()
  userId: number

  @Column()
  title: string

  @Column({ default: TaskStatusEnum.OnGoing })
  status: TaskStatusEnum

  @Column({ nullable: true })
  description?: string

  @Column({ nullable: true })
  dueDate?: Date

  @CreateDateColumn()
  createdAt: Date

  @UpdateDateColumn()
  updatedAt: Date
}
```

**After:**
```typescript
import { TaskPriorityEnum, TaskStatusEnum } from '@domain/entities/task.entity'

@Entity('tasks')
export class Task {
  @PrimaryGeneratedColumn()
  id: number

  @Column()
  userId: number

  @Column()
  title: string

  @Column({ default: TaskStatusEnum.OnGoing })
  status: TaskStatusEnum

  @Column({ default: TaskPriorityEnum.Medium }) // ← new column with default
  priority: TaskPriorityEnum

  @Column({ nullable: true })
  description?: string

  @Column({ nullable: true })
  dueDate?: Date

  @CreateDateColumn()
  createdAt: Date

  @UpdateDateColumn()
  updatedAt: Date
}
```

### 1d. Repository Implementation — `toEntity()` mapping

**Before:**
```typescript
private toEntity(task: Task): TaskEntity {
  return new TaskEntity(
    task.id,
    task.userId,
    task.title,
    task.status,
    task.createdAt,
    task.updatedAt,
    task.description,
    task.dueDate,
  )
}
```

**After:**
```typescript
private toEntity(task: Task): TaskEntity {
  return new TaskEntity(
    task.id,
    task.userId,
    task.title,
    task.status,
    task.priority,    // ← new field passed to domain entity
    task.createdAt,
    task.updatedAt,
    task.description,
    task.dueDate,
  )
}
```

### 1e. Create DTO — `src/adapters/controllers/tasks/dto/create-task.dto.ts`

**Add to existing DTO class:**
```typescript
@ApiProperty({ required: false, enum: TaskPriorityEnum })
@IsOptional()
@IsEnum(TaskPriorityEnum)
priority?: TaskPriorityEnum
```

### 1f. Presenter — `src/adapters/controllers/tasks/presenters/get-detail-task.presenter.ts`

**Add to existing presenter class:**
```typescript
@ApiProperty({ enum: TaskPriorityEnum })
priority: TaskPriorityEnum

constructor(task: TaskEntity) {
  this.id = task.id
  this.title = task.title
  this.status = task.status
  this.priority = task.priority  // ← new mapping
  this.description = task.description
  this.dueDate = task.dueDate
}
```

### 1g. Migration

```bash
docker exec -it app-api npm run migration:generate --name=add-priority-to-tasks
```

### 1h. Stub Update — `test/stubs/task.stub.ts`

**Before:**
```typescript
export const createTaskStub = (
  overrides: Partial<{ userId: number; status: TaskStatusEnum }> = {},
): TaskEntity => {
  const now = new Date()
  return new TaskEntity(
    1,
    overrides.userId ?? 1,
    'Task 1',
    overrides.status ?? TaskStatusEnum.Completed,
    now,
    now,
    'Description 1',
    now,
  )
}
```

**After:**
```typescript
export const createTaskStub = (
  overrides: Partial<{ userId: number; status: TaskStatusEnum }> = {},
): TaskEntity => {
  const now = new Date()
  return new TaskEntity(
    1,
    overrides.userId ?? 1,
    'Task 1',
    overrides.status ?? TaskStatusEnum.Completed,
    TaskPriorityEnum.Medium,  // ← new field with default value
    now,
    now,
    'Description 1',
    now,
  )
}
```

---

## Pattern 2: Adding a `DELETE /tasks/:id` Endpoint

Scenario: The TasksController has GET, POST, PATCH but no DELETE endpoint. Add soft-delete or hard-delete.

### 2a. Use Case — `src/use-cases/tasks/delete-task.use-case.ts` (new file)

```typescript
import { Inject, Injectable } from '@nestjs/common'

import { IException } from '@domain/exceptions/exceptions.interface'
import { ITaskRepository } from '@domain/repositories/task.repository.interface'

@Injectable()
export class DeleteTaskUseCase {
  constructor(
    @Inject(ITaskRepository)
    private readonly taskRepository: ITaskRepository,
    @Inject(IException)
    private readonly exceptionsService: IException,
  ) {}

  async execute(params: { id: number; userId: number }): Promise<boolean> {
    const task = await this.taskRepository.findOneTask(params)

    if (!task) {
      this.exceptionsService.notFoundException({
        type: 'TaskNotFoundException',
        message: 'Task not found',
      })
    }

    return this.taskRepository.deleteTask(params)
  }
}
```

### 2b. Repository Interface — add `deleteTask` method

```typescript
// Add to ITaskRepository interface in src/domain/repositories/task.repository.interface.ts
deleteTask(params: { id: number; userId: number }): Promise<boolean>
```

### 2c. Repository Implementation — implement `deleteTask`

```typescript
// Add to TaskRepository class in src/infrastructure/databases/postgresql/repositories/task.repository.ts
async deleteTask(params: { id: number; userId: number }): Promise<boolean> {
  const result = await this.taskRepository.delete({
    id: params.id,
    userId: params.userId,
  })
  return (result.affected ?? 0) > 0
}
```

### 2d. Controller — add method to `tasks.controller.ts`

```typescript
import { Delete, Param, ParseIntPipe } from '@nestjs/common'
import { DeleteTaskUseCase } from '@use-cases/tasks/delete-task.use-case'

// Add to constructor:
// private readonly deleteTaskUseCase: DeleteTaskUseCase

@Delete(':id')
@ApiBearerAuth()
@CheckPolicies({ action: 'delete', subject: 'Task' })
async remove(
  @User('id') userId: number,
  @Param('id', ParseIntPipe) id: number,
) {
  return this.deleteTaskUseCase.execute({ id, userId })
}
```

### 2e. Module — register use case in `src/modules/task.module.ts`

```typescript
import { DeleteTaskUseCase } from '@use-cases/tasks/delete-task.use-case'

// Add to providers array:
providers: [
  { provide: ITaskRepository, useClass: TaskRepository },
  CountTasksUseCase,
  GetListTasksUseCase,
  CreateTaskUseCase,
  UpdateTaskUseCase,
  DeleteTaskUseCase,  // ← new use case
],
```

### 2f. CASL — grant delete permission

```typescript
// In src/infrastructure/services/casl/casl-ability.factory.ts
// Update the regular user rules:
can('read', 'Task')
can(['create', 'update', 'delete'], 'Task')  // ← add 'delete'
```

### 2g. Use Case Test — `test/use-cases/tasks/delete-task.use-case.spec.ts` (new file)

```typescript
import { Test, TestingModule } from '@nestjs/testing'

import { createTaskStub } from 'test/stubs/task.stub'

import { IException } from '@domain/exceptions/exceptions.interface'
import { ITaskRepository } from '@domain/repositories/task.repository.interface'

import { DeleteTaskUseCase } from '@use-cases/tasks/delete-task.use-case'

describe('DeleteTaskUseCase', () => {
  let useCase: DeleteTaskUseCase
  let taskRepository: ITaskRepository
  let exceptionsService: IException

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        DeleteTaskUseCase,
        {
          provide: ITaskRepository,
          useValue: {
            findOneTask: jest.fn(),
            deleteTask: jest.fn(),
          },
        },
        {
          provide: IException,
          useValue: {
            notFoundException: jest.fn(),
          },
        },
      ],
    }).compile()

    useCase = module.get<DeleteTaskUseCase>(DeleteTaskUseCase)
    taskRepository = module.get<ITaskRepository>(ITaskRepository)
    exceptionsService = module.get<IException>(IException)
  })

  it('should delete a task successfully', async () => {
    // Arrange
    const inputParams = { id: 1, userId: 1 }
    const mockTask = createTaskStub()

    jest.spyOn(taskRepository, 'findOneTask').mockResolvedValueOnce(mockTask)
    jest.spyOn(taskRepository, 'deleteTask').mockResolvedValueOnce(true)

    // Act
    const actualResult = await useCase.execute(inputParams)

    // Assert
    expect(taskRepository.findOneTask).toHaveBeenCalledWith(inputParams)
    expect(taskRepository.deleteTask).toHaveBeenCalledWith(inputParams)
    expect(actualResult).toBe(true)
  })

  it('should throw not found when task does not exist', async () => {
    // Arrange
    const inputParams = { id: 999, userId: 1 }

    jest.spyOn(taskRepository, 'findOneTask').mockResolvedValueOnce(null)

    // Act
    await useCase.execute(inputParams)

    // Assert
    expect(exceptionsService.notFoundException).toHaveBeenCalledWith({
      type: 'TaskNotFoundException',
      message: 'Task not found',
    })
  })
})
```

### 2h. Controller Test — add to `tasks.controller.spec.ts`

```typescript
// Add to providers in beforeEach:
{
  provide: DeleteTaskUseCase,
  useValue: { execute: jest.fn() },
},

// Add test:
describe('remove', () => {
  it('should call deleteTaskUseCase.execute and return the result', async () => {
    const userId = 1
    const id = 1

    jest.spyOn(deleteTaskUseCase, 'execute').mockResolvedValue(true)

    const result = await controller.remove(userId, id)

    expect(deleteTaskUseCase.execute).toHaveBeenCalledWith({
      id: id,
      userId: userId,
    })
    expect(result).toBe(true)
  })
})
```

---

## Pattern 3: Adding a `Task ↔ Comment` Relation (One-to-Many)

Scenario: A Task can have many Comments. Each Comment belongs to one Task and one User.

### 3a. TypeORM Entity — Task side (`@OneToMany`)

```typescript
// src/infrastructure/databases/postgresql/entities/task.entity.ts
import { OneToMany } from 'typeorm'
import { Comment } from './comment.entity'

@Entity('tasks')
export class Task {
  // ... existing columns ...

  @OneToMany(() => Comment, (comment) => comment.task)
  comments?: Comment[]
}
```

### 3b. TypeORM Entity — Comment side (`@ManyToOne`)

```typescript
// src/infrastructure/databases/postgresql/entities/comment.entity.ts
import {
  Column,
  CreateDateColumn,
  Entity,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
} from 'typeorm'

import { Task } from './task.entity'

@Entity('comments')
export class Comment {
  @PrimaryGeneratedColumn()
  id: number

  @Column()
  userId: number

  @Column()
  taskId: number

  @Column()
  content: string

  @ManyToOne(() => Task, (task) => task.comments, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'taskId' })
  task?: Task

  @CreateDateColumn()
  createdAt: Date

  @UpdateDateColumn()
  updatedAt: Date
}
```

### 3c. Repository Implementation — fetching with relations

```typescript
// When you need to load comments with a task:
async findOneTaskWithComments(params: { id: number; userId: number }): Promise<TaskEntity | null> {
  const task = await this.taskRepository.findOne({
    where: { id: params.id, userId: params.userId },
    relations: ['comments'],
  })
  if (!task) return null
  return this.toEntity(task)
}
```

### 3d. Domain Entity — optional relation field

```typescript
// src/domain/entities/task.entity.ts
import { CommentEntity } from './comment.entity'

export class TaskEntity {
  constructor(
    public readonly id: number,
    public userId: number,
    public title: string,
    private _status: TaskStatusEnum,
    public priority: TaskPriorityEnum,
    public readonly createdAt: Date,
    public readonly updatedAt: Date,
    public description?: string,
    public dueDate?: Date,
    public comments?: CommentEntity[], // ← optional relation
  ) {}
}
```

### 3e. Migration

```bash
docker exec -it app-api npm run migration:generate --name=add-task-comment-relation
```

---

## Pattern 4: Modifying Business Logic — Adding Validation to `CreateTaskUseCase`

Scenario: Add a rule that prevents creating more than 50 ongoing tasks per user.

### 4a. Use Case — `src/use-cases/tasks/create-task.use-case.ts`

**Before:**
```typescript
@Injectable()
export class CreateTaskUseCase {
  constructor(
    @Inject(ITaskRepository)
    private readonly taskRepository: ITaskRepository,
  ) {}

  execute(
    dto: Pick<TaskEntity, 'title' | 'description' | 'dueDate'> & {
      priority?: TaskPriorityEnum
    },
    userId: number,
  ): Promise<TaskEntity> {
    return this.taskRepository.createTask({
      ...dto,
      userId,
      priority: dto.priority ?? TaskPriorityEnum.Medium,
    })
  }
}
```

**After:**
```typescript
@Injectable()
export class CreateTaskUseCase {
  private static readonly MAX_ONGOING_TASKS = 50

  constructor(
    @Inject(ITaskRepository)
    private readonly taskRepository: ITaskRepository,
    @Inject(IException)
    private readonly exceptionsService: IException,
  ) {}

  async execute(
    dto: Pick<TaskEntity, 'title' | 'description' | 'dueDate'> & {
      priority?: TaskPriorityEnum
    },
    userId: number,
  ): Promise<TaskEntity> {
    await this.validateTaskLimit(userId)

    return this.taskRepository.createTask({
      ...dto,
      userId,
      priority: dto.priority ?? TaskPriorityEnum.Medium,
    })
  }

  private async validateTaskLimit(userId: number): Promise<void> {
    const count = await this.taskRepository.countTasks({
      userId,
      status: TaskStatusEnum.OnGoing,
    })

    if (count >= CreateTaskUseCase.MAX_ONGOING_TASKS) {
      this.exceptionsService.badRequestException({
        type: 'TaskLimitExceededException',
        message: `Cannot create more than ${CreateTaskUseCase.MAX_ONGOING_TASKS} ongoing tasks`,
      })
    }
  }
}
```

### 4b. Updated Test — `test/use-cases/tasks/create-task.use-case.spec.ts`

```typescript
import { Test, TestingModule } from '@nestjs/testing'

import { createTaskStub } from 'test/stubs/task.stub'

import {
  TaskPriorityEnum,
  TaskStatusEnum,
} from '@domain/entities/task.entity'
import { IException } from '@domain/exceptions/exceptions.interface'
import { ITaskRepository } from '@domain/repositories/task.repository.interface'

import { CreateTaskUseCase } from '@use-cases/tasks/create-task.use-case'

describe('CreateTaskUseCase', () => {
  let useCase: CreateTaskUseCase
  let taskRepository: ITaskRepository
  let exceptionsService: IException

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        CreateTaskUseCase,
        {
          provide: ITaskRepository,
          useValue: {
            createTask: jest.fn(),
            countTasks: jest.fn(),
          },
        },
        {
          provide: IException,
          useValue: {
            badRequestException: jest.fn(),
          },
        },
      ],
    }).compile()

    useCase = module.get<CreateTaskUseCase>(CreateTaskUseCase)
    taskRepository = module.get<ITaskRepository>(ITaskRepository)
    exceptionsService = module.get<IException>(IException)
  })

  it('should create a task with default priority', async () => {
    // Arrange
    const inputPayload = { title: 'Task 1' }
    const expectedTask = createTaskStub()

    jest.spyOn(taskRepository, 'countTasks').mockResolvedValueOnce(5)
    jest.spyOn(taskRepository, 'createTask').mockResolvedValueOnce(expectedTask)

    // Act
    const actualResult = await useCase.execute(inputPayload, 1)

    // Assert
    expect(taskRepository.countTasks).toHaveBeenCalledWith({
      userId: 1,
      status: TaskStatusEnum.OnGoing,
    })
    expect(taskRepository.createTask).toHaveBeenCalledWith({
      ...inputPayload,
      userId: 1,
      priority: TaskPriorityEnum.Medium,
    })
    expect(actualResult).toEqual(expectedTask)
  })

  it('should throw when task limit is exceeded', async () => {
    // Arrange
    const inputPayload = { title: 'Task 51' }

    jest.spyOn(taskRepository, 'countTasks').mockResolvedValueOnce(50)

    // Act
    await useCase.execute(inputPayload, 1)

    // Assert
    expect(exceptionsService.badRequestException).toHaveBeenCalledWith({
      type: 'TaskLimitExceededException',
      message: 'Cannot create more than 50 ongoing tasks',
    })
  })
})
```

---

## Pattern 5: Adding a New Enum Value — `TaskStatusEnum.Cancelled`

Scenario: Add a `Cancelled` status to `TaskStatusEnum`.

### 5a. Domain Entity — `src/domain/entities/task.entity.ts`

**Before:**
```typescript
export enum TaskStatusEnum {
  Completed = 2,
  OnGoing = 3,
}
```

**After:**
```typescript
export enum TaskStatusEnum {
  Completed = 2,
  OnGoing = 3,
  Cancelled = 4, // ← new value, does NOT change existing numbers
}
```

### 5b. Domain Entity — add state transition method

```typescript
export class TaskEntity {
  // ... existing code ...

  cancel(): void {
    if (this.status === TaskStatusEnum.Completed) {
      throw new Error('Completed tasks cannot be cancelled.')
    }
    this._status = TaskStatusEnum.Cancelled
  }
}
```

### 5c. TypeORM Entity — verify default is still valid

```typescript
// No change needed if default is TaskStatusEnum.OnGoing — it still exists.
@Column({ default: TaskStatusEnum.OnGoing })
status: TaskStatusEnum
```

### 5d. Migration

Since `TaskStatusEnum` uses integer values and the column type is an integer, no migration is needed for adding a new enum value. The new integer `4` is already valid for the existing column.

If the column used a PostgreSQL `enum` type instead, a migration would be required:
```bash
docker exec -it app-api npm run migration:generate --name=add-cancelled-status-to-tasks
```

### 5e. DTOs — verify validators accept new value

```typescript
// In update-task.dto.ts — @IsEnum already accepts all values in the enum:
@ApiProperty({ required: false, enum: TaskStatusEnum })
@IsOptional()
@IsEnum(TaskStatusEnum)
status?: TaskStatusEnum
// No change needed — @IsEnum(TaskStatusEnum) automatically includes Cancelled
```

### 5f. Presenter — no change needed

The presenter maps `task.status` directly. Since `TaskStatusEnum.Cancelled` is a valid value of the same type, presenters work without modification.

### 5g. Test Stub Update — add coverage for new status

```typescript
// test/stubs/task.stub.ts — add overrides support for new status
export const createTaskStub = (
  overrides: Partial<{ userId: number; status: TaskStatusEnum }> = {},
): TaskEntity => {
  const now = new Date()
  return new TaskEntity(
    1,
    overrides.userId ?? 1,
    'Task 1',
    overrides.status ?? TaskStatusEnum.Completed,
    TaskPriorityEnum.Medium,
    now,
    now,
    'Description 1',
    now,
  )
}

// Usage in tests:
const cancelledTask = createTaskStub({ status: TaskStatusEnum.Cancelled })
```

### 5h. Entity Method Test

```typescript
describe('TaskEntity', () => {
  describe('cancel', () => {
    it('should cancel an ongoing task', () => {
      const task = createTaskStub({ status: TaskStatusEnum.OnGoing })

      task.cancel()

      expect(task.status).toBe(TaskStatusEnum.Cancelled)
    })

    it('should throw when cancelling a completed task', () => {
      const task = createTaskStub({ status: TaskStatusEnum.Completed })

      expect(() => task.cancel()).toThrow(
        'Completed tasks cannot be cancelled.',
      )
    })
  })
})
```
