# Common Bugs Catalog

A catalog of the most frequent bugs in this NestJS Clean Architecture project, organized by symptom. Each entry includes the symptom, root cause, and full TypeScript code showing the broken version and the fix.

---

## Bug 1: toEntity() Missing Field

**Symptom:** API returns `undefined` for a field that exists in the database.

**Root Cause:** The repository's `toEntity()` method doesn't pass the field to the domain entity constructor, or passes it in the wrong position.

**Broken Code:**

```typescript
// src/infrastructure/databases/postgresql/repositories/task.repository.ts
private toEntity(task: Task): TaskEntity {
  return new TaskEntity(
    task.id,
    task.userId,
    task.title,
    task.status,
    task.priority,
    task.createdAt,
    task.updatedAt,
    // ❌ missing task.description and task.dueDate
  )
}
```

**Fixed Code:**

```typescript
private toEntity(task: Task): TaskEntity {
  return new TaskEntity(
    task.id,
    task.userId,
    task.title,
    task.status,
    task.priority,
    task.createdAt,
    task.updatedAt,
    task.description,  // ✅ added
    task.dueDate,      // ✅ added
  )
}
```

**Prevention:** When adding a new field to a domain entity, always update `toEntity()` in every repository implementation. Search for all `new XxxEntity(` calls across the codebase.

---

## Bug 2: Symbol Injection Mismatch

**Symptom:** Runtime error: `Nest can't resolve dependencies of CreateTaskUseCase (?)`. The `?` indicates NestJS cannot find the provider for one of the constructor parameters.

**Root Cause:** The module does not bind the Symbol token to a concrete repository class, or uses a string instead of the Symbol.

**Broken Code:**

```typescript
// src/modules/task.module.ts
@Module({
  imports: [TypeOrmModule.forFeature([Task]), CaslModule, ExceptionsModule],
  controllers: [TasksController],
  providers: [
    // ❌ Missing repository binding — NestJS cannot resolve ITaskRepository
    CreateTaskUseCase,
    GetListTasksUseCase,
  ],
})
export class TasksModule {}
```

**Fixed Code:**

```typescript
@Module({
  imports: [TypeOrmModule.forFeature([Task]), CaslModule, ExceptionsModule],
  controllers: [TasksController],
  providers: [
    {
      provide: ITaskRepository,       // ✅ Symbol token
      useClass: TaskRepository,       // ✅ Concrete implementation
    },
    CreateTaskUseCase,
    GetListTasksUseCase,
  ],
})
export class TasksModule {}
```

**Also check the use case side:**

```typescript
// ❌ Wrong — using a string token
@Inject('ITaskRepository')
private readonly taskRepository: ITaskRepository

// ✅ Correct — using the Symbol token
@Inject(ITaskRepository)
private readonly taskRepository: ITaskRepository
```

**Prevention:** Always import the Symbol constant from the domain repository interface file and use it in both `@Inject()` and `provide:`.

---

## Bug 3: Presenter Not Updated After Entity Change

**Symptom:** A new field exists in the domain entity and database, but the API response does not include it. No error is thrown — the field is silently dropped.

**Root Cause:** The presenter constructor doesn't map the new field from the domain entity.

**Broken Code:**

```typescript
// src/adapters/controllers/tasks/presenters/get-detail-task.presenter.ts
export class GetDetailTaskPresenter {
  @ApiProperty()
  id: number

  @ApiProperty()
  title: string

  @ApiProperty({ enum: TaskStatusEnum })
  status: TaskStatusEnum

  @ApiProperty({ enum: TaskPriorityEnum })
  priority: TaskPriorityEnum

  // ❌ Missing description and dueDate fields

  constructor(task: TaskEntity) {
    this.id = task.id
    this.title = task.title
    this.status = task.status
    this.priority = task.priority
    // ❌ Not mapping description or dueDate
  }
}
```

**Fixed Code:**

```typescript
export class GetDetailTaskPresenter {
  @ApiProperty()
  id: number

  @ApiProperty()
  title: string

  @ApiProperty({ enum: TaskStatusEnum })
  status: TaskStatusEnum

  @ApiProperty({ enum: TaskPriorityEnum })
  priority: TaskPriorityEnum

  @ApiProperty({ required: false })
  description?: string              // ✅ added

  @ApiProperty({ required: false })
  dueDate?: Date                    // ✅ added

  constructor(task: TaskEntity) {
    this.id = task.id
    this.title = task.title
    this.status = task.status
    this.priority = task.priority
    this.description = task.description  // ✅ added
    this.dueDate = task.dueDate          // ✅ added
  }
}
```

**Prevention:** When adding a new field to a domain entity, search for all presenter classes that consume that entity and update them.

---

## Bug 4: DTO Validation Mismatch

**Symptom:** Valid input is rejected with HTTP 400 (e.g., a PATCH endpoint rejects a partial update because a field is "required"). Or invalid input is accepted without validation.

**Root Cause:** Wrong class-validator decorator or missing `@IsOptional()` on a field that should be optional for updates.

**Broken Code:**

```typescript
// src/adapters/controllers/tasks/dto/update-task.dto.ts
export class UpdateTaskDto {
  @ApiProperty()
  @IsString()
  // ❌ Missing @IsOptional() — this field is required but updates should be partial
  title: string

  @ApiProperty({ required: false })
  @IsString()
  @IsOptional()
  description?: string

  @ApiProperty({ required: false, enum: TaskPriorityEnum })
  @IsNumber()
  // ❌ Missing @IsOptional()
  // ❌ Missing @IsEnum() — accepts any number, not just valid priorities
  priority: TaskPriorityEnum
}
```

**Fixed Code:**

```typescript
export class UpdateTaskDto {
  @ApiProperty({ required: false })
  @IsString()
  @IsOptional()                     // ✅ added — title is optional for updates
  title?: string

  @ApiProperty({ required: false })
  @IsString()
  @IsOptional()
  description?: string

  @ApiProperty({ required: false, enum: TaskPriorityEnum })
  @IsEnum(TaskPriorityEnum)         // ✅ validates against enum values
  @IsOptional()                     // ✅ added — priority is optional for updates
  priority?: TaskPriorityEnum
}
```

**Prevention:** For update DTOs, mark every field as `@IsOptional()` and use `?` on the TypeScript type. Use `@IsEnum()` for enum fields, not `@IsNumber()`.

---

## Bug 5: CASL Authorization Missing for New Subject

**Symptom:** HTTP 403 Forbidden on all endpoints for a newly added feature, even for admin users.

**Root Cause:** The new entity's subject string is not added to the `TSubject` type or the ability factory doesn't define rules for it.

**Broken Code:**

```typescript
// src/domain/services/ability.interface.ts
export type TAction = 'manage' | 'create' | 'read' | 'update' | 'delete'
export type TSubject = 'all' | 'Task'
// ❌ Missing 'Comment' — CASL will reject any action on 'Comment' subject
```

```typescript
// src/infrastructure/services/casl/casl-ability.factory.ts
createForUser(user: UserEntity): TAppAbility {
  const { can, build } = new AbilityBuilder<TAppAbility>(createMongoAbility)

  if (user.role === RoleEnum.Admin) {
    can('manage', 'all')
  } else {
    can('read', 'Task')
    can(['create', 'update'], 'Task')
    // ❌ No rules for 'Comment' — regular users get 403
  }

  return build()
}
```

**Fixed Code:**

```typescript
// src/domain/services/ability.interface.ts
export type TAction = 'manage' | 'create' | 'read' | 'update' | 'delete'
export type TSubject = 'all' | 'Task' | 'Comment'  // ✅ added 'Comment'
```

```typescript
// src/infrastructure/services/casl/casl-ability.factory.ts
createForUser(user: UserEntity): TAppAbility {
  const { can, build } = new AbilityBuilder<TAppAbility>(createMongoAbility)

  if (user.role === RoleEnum.Admin) {
    can('manage', 'all')
  } else {
    can('read', 'Task')
    can(['create', 'update'], 'Task')
    can('read', 'Comment')                  // ✅ added
    can(['create', 'update'], 'Comment')    // ✅ added
  }

  return build()
}
```

**Prevention:** When adding a new feature with a controller that uses `@CheckPolicies`, always: (1) add the subject to `TSubject`, (2) add ability rules in the factory, (3) use the exact same subject string in `@CheckPolicies`.

---

## Bug 6: Domain Entity Constructor Parameter Order

**Symptom:** Fields appear to be swapped — e.g., the `title` field contains the `description` value or vice versa. No error is thrown because both are strings.

**Root Cause:** The `toEntity()` method passes constructor arguments in the wrong order. TypeScript does not catch this when types overlap (e.g., both are `string`).

**Broken Code:**

```typescript
// src/infrastructure/databases/postgresql/repositories/task.repository.ts
private toEntity(task: Task): TaskEntity {
  return new TaskEntity(
    task.id,
    task.userId,
    task.title,
    task.status,
    task.priority,
    task.createdAt,
    task.updatedAt,
    task.dueDate,       // ❌ dueDate is in the description position (8th arg)
    task.description,   // ❌ description is in the dueDate position (9th arg)
  )
}
```

**Domain entity constructor for reference:**

```typescript
// src/domain/entities/task.entity.ts
constructor(
  public readonly id: number,        // 1st
  public userId: number,             // 2nd
  public title: string,              // 3rd
  private _status: TaskStatusEnum,   // 4th
  public priority: TaskPriorityEnum, // 5th
  public readonly createdAt: Date,   // 6th
  public readonly updatedAt: Date,   // 7th
  public description?: string,       // 8th ← optional string
  public dueDate?: Date,             // 9th ← optional Date
)
```

**Fixed Code:**

```typescript
private toEntity(task: Task): TaskEntity {
  return new TaskEntity(
    task.id,
    task.userId,
    task.title,
    task.status,
    task.priority,
    task.createdAt,
    task.updatedAt,
    task.description,   // ✅ 8th arg = description (string)
    task.dueDate,       // ✅ 9th arg = dueDate (Date)
  )
}
```

**Prevention:** Always reference the domain entity constructor when writing `toEntity()`. Consider adding a comment with parameter names. When types overlap (both `string`), extra care is needed since TypeScript won't catch the swap.

---

## Bug 7: Test Stub Out of Date

**Symptom:** Tests fail after adding a new required field to an entity. Error: `Expected N arguments, but got M` in the stub factory.

**Root Cause:** The stub factory in `test/stubs/` creates entities with the old constructor signature.

**Broken Code:**

```typescript
// test/stubs/task.stub.ts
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
    // ❌ Missing description and dueDate — constructor now requires them
  )
}
```

**Fixed Code:**

```typescript
export const createTaskStub = (
  overrides: Partial<{
    userId: number
    status: TaskStatusEnum
    description: string    // ✅ added to overrides type
    dueDate: Date          // ✅ added to overrides type
  }> = {},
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
    overrides.description ?? 'Description 1',  // ✅ added
    overrides.dueDate ?? now,                   // ✅ added
  )
}
```

**Prevention:** After modifying a domain entity constructor, search `test/stubs/` for the entity name and update all stub factories. Run the full test suite to catch any remaining mismatches.

---

## Bug 8: Migration Not Run

**Symptom:** `QueryFailedError: column "xxx" does not exist` at runtime. The TypeORM entity has a `@Column()` that the database doesn't have yet.

**Root Cause:** A new column was added to the TypeORM entity but no migration was generated and run.

**Diagnosis:**

```bash
# Check if there's a pending migration
docker exec -it app-api npm run migration:run
```

**Fix:**

```bash
# Generate a migration from the entity diff
docker exec -it app-api npm run migration:generate --name=add-xxx-to-tasks

# Run the new migration
docker exec -it app-api npm run migration:run
```

**Important rules for migrations:**
- Never edit an existing migration file that has been committed
- Always generate migrations — don't write them manually unless necessary
- Migration files go in `database/migrations/`
- Name migrations in kebab-case: `add-due-date-to-tasks`, `create-comments-table`

**Prevention:** After adding or changing a `@Column()` in a TypeORM entity, immediately generate and run a migration before testing.

---

## Bug 9: Circular Module Dependency

**Symptom:** NestJS throws `A circular dependency has been detected` at startup. The application fails to bootstrap.

**Root Cause:** Module A imports Module B, and Module B imports Module A.

**Broken Code:**

```typescript
// src/modules/task.module.ts
@Module({
  imports: [CommentModule],  // ❌ TaskModule depends on CommentModule
  // ...
})
export class TasksModule {}

// src/modules/comment.module.ts
@Module({
  imports: [TasksModule],   // ❌ CommentModule depends on TasksModule → circular!
  // ...
})
export class CommentModule {}
```

**Fixed Code (Option 1 — forwardRef):**

```typescript
// src/modules/task.module.ts
@Module({
  imports: [forwardRef(() => CommentModule)],  // ✅ breaks the cycle
  // ...
})
export class TasksModule {}

// src/modules/comment.module.ts
@Module({
  imports: [forwardRef(() => TasksModule)],    // ✅ breaks the cycle
  // ...
})
export class CommentModule {}
```

**Fixed Code (Option 2 — restructure, preferred):**

Extract the shared dependency into a separate module that both can import without circularity. For example, create a `SharedTaskRepository` module that both `TasksModule` and `CommentModule` import.

**Prevention:** Before adding a module import, check if the target module already imports the current module. Prefer one-directional dependencies. Use `forwardRef()` only as a last resort.

---

## Bug 10: Missing @Injectable() Decorator

**Symptom:** The use case or service is not instantiated properly. You may see `undefined` when trying to use an injected dependency, or NestJS throws a provider resolution error.

**Root Cause:** The class is missing the `@Injectable()` decorator, so NestJS doesn't manage it as a provider.

**Broken Code:**

```typescript
// src/use-cases/tasks/create-task.use-case.ts
// ❌ Missing @Injectable() decorator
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

**Fixed Code:**

```typescript
import { Inject, Injectable } from '@nestjs/common'

@Injectable()  // ✅ added — NestJS can now manage this class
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

**Prevention:** Every class registered in a module's `providers` array must have `@Injectable()`. Use your IDE's "missing decorator" linting or a code review checklist.
