# Controller Tests

Complete patterns for testing controllers in this project. Two distinct test types exist: controller method tests and DTO validation tests.

---

## Controller Method Tests

### Setup: Controller with PoliciesGuard

Use this pattern for any controller that uses `@CheckPolicies(...)`. Always override `PoliciesGuard` and provide `'ABILITY_FACTORY_INTERFACE'`:

```typescript
import { Test, type TestingModule } from '@nestjs/testing'

import { createTaskStub } from 'test/stubs/task.stub'

import { CountTasksUseCase } from '@use-cases/tasks/count-tasks.use-case'
import { CreateTaskUseCase } from '@use-cases/tasks/create-task.use-case'
import { GetDetailTaskUseCase } from '@use-cases/tasks/get-detail-task.use-case'
import { GetListTasksUseCase } from '@use-cases/tasks/get-list-tasks.use-case'
import { UpdateTaskUseCase } from '@use-cases/tasks/update-task.use-case'

import { PoliciesGuard } from '@adapters/controllers/common/guards/policies.guard'
import { CountTasksPresenter } from '@adapters/controllers/tasks/presenters/count-tasks.presenter'
import { CreateTaskPresenter } from '@adapters/controllers/tasks/presenters/create-tasks.presenter'
import { GetListTasksPresenter } from '@adapters/controllers/tasks/presenters/get-list-tasks.presenter'
import { TasksController } from '@adapters/controllers/tasks/tasks.controller'

describe('TasksController', () => {
  let controller: TasksController
  let createTaskUseCase: CreateTaskUseCase
  let getListTasksUseCase: GetListTasksUseCase

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      controllers: [TasksController],
      providers: [
        // Mock every use case the controller injects — provide all even if not tested here
        { provide: GetListTasksUseCase, useValue: { execute: jest.fn() } },
        { provide: CreateTaskUseCase, useValue: { execute: jest.fn() } },
        { provide: GetDetailTaskUseCase, useValue: { execute: jest.fn() } },
        { provide: UpdateTaskUseCase, useValue: { execute: jest.fn() } },
        { provide: CountTasksUseCase, useValue: { execute: jest.fn() } },
        // String token — not a Symbol
        { provide: 'ABILITY_FACTORY_INTERFACE', useValue: {} },
      ],
    })
      .overrideGuard(PoliciesGuard)
      .useValue({ canActivate: () => true })
      .compile()

    controller = module.get<TasksController>(TasksController)
    createTaskUseCase = module.get<CreateTaskUseCase>(CreateTaskUseCase)
    getListTasksUseCase = module.get<GetListTasksUseCase>(GetListTasksUseCase)
  })
```

### Setup: Auth Controller (Public Routes — No Guard Override)

Auth routes are public and do not use `PoliciesGuard`. Omit `overrideGuard` and `'ABILITY_FACTORY_INTERFACE'`:

```typescript
describe('AuthController', () => {
  let controller: AuthController
  let loginUseCase: LoginUseCase

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      controllers: [AuthController],
      providers: [
        { provide: LoginUseCase, useValue: { execute: jest.fn() } },
        { provide: RefreshUseCase, useValue: { execute: jest.fn() } },
      ],
    }).compile()

    controller = module.get<AuthController>(AuthController)
    loginUseCase = module.get<LoginUseCase>(LoginUseCase)
  })
```

---

## Pattern: Controller Method — Verify Delegation and Presenter

The controller test verifies two things:
1. The use case is called with the correct merged arguments (DTO + userId)
2. The result is wrapped in the correct Presenter

```typescript
describe('create', () => {
  it('should call createTaskUseCase.execute and return the result', async () => {
    // Arrange
    const inputDto: CreateTaskDto = { title: 'Task title' }
    const inputUserId = 1
    const mockTask = createTaskStub()

    jest.spyOn(createTaskUseCase, 'execute').mockResolvedValueOnce(mockTask)

    // Act
    const actualResult = await controller.create(inputDto, inputUserId)

    // Assert
    expect(createTaskUseCase.execute).toHaveBeenCalledWith(
      {
        title: inputDto.title,
        description: inputDto.description,
        dueDate: inputDto.dueDate,
        priority: inputDto.priority,
      },
      inputUserId,
    )
    expect(actualResult).toEqual(new CreateTaskPresenter(mockTask))
  })
})
```

---

## Pattern: Controller Method — List Result (array of Presenters)

```typescript
describe('findAll', () => {
  it('should call getListTasksUseCase.execute and return the result', async () => {
    // Arrange
    const inputDto: GetListTasksDto = { status: TaskStatusEnum.Completed, size: 10 }
    const inputUserId = 1
    const mockTasks = [createTaskStub()]

    jest.spyOn(getListTasksUseCase, 'execute').mockResolvedValueOnce(mockTasks)

    // Act
    const actualResult = await controller.findAll(inputDto, inputUserId)

    // Assert
    expect(getListTasksUseCase.execute).toHaveBeenCalledWith({
      ...inputDto,
      userId: inputUserId,
    })
    expect(actualResult).toEqual(
      mockTasks.map((task) => new GetListTasksPresenter(task)),
    )
  })
})
```

---

## Pattern: Controller Method — Scalar Result (count, boolean)

```typescript
describe('count', () => {
  it('should call countTasksUseCase.execute and return the result', async () => {
    // Arrange
    const inputDto: CountTasksDto = { status: TaskStatusEnum.Completed }
    const inputUserId = 1
    const mockCount = 10

    jest.spyOn(countTasksUseCase, 'execute').mockResolvedValueOnce(mockCount)

    // Act
    const actualResult = await controller.count(inputDto, inputUserId)

    // Assert
    expect(countTasksUseCase.execute).toHaveBeenCalledWith({
      userId: inputUserId,
      ...inputDto,
    })
    expect(actualResult).toEqual(new CountTasksPresenter(mockCount))
  })
})
```

---

## Pattern: Controller Method — Error Propagation

```typescript
it('should throw if loginUseCase.execute throws', async () => {
  // Arrange
  const inputDto: LoginDto = { username: 'user@example.com', password: 'password' }

  jest.spyOn(loginUseCase, 'execute').mockImplementation(() => {
    throw new Error('Test error')
  })

  // Act + Assert
  await expect(controller.login(inputDto, mockRes)).rejects.toThrow(Error)
})
```

---

## DTO Validation Tests

DTO tests do not need a `TestingModule`. Import `validate` from `class-validator` and instantiate the DTO directly.

```typescript
import { validate } from 'class-validator'

import { TaskPriorityEnum } from '@domain/entities/task.entity'

import { CreateTaskDto } from '@adapters/controllers/tasks/dto/create-task.dto'

describe('CreateTaskDto', () => {
  let dto: CreateTaskDto

  beforeEach(() => {
    dto = new CreateTaskDto()
    dto.title = 'Test title'
    dto.description = 'Test description'
    dto.dueDate = new Date().toISOString() as unknown as Date
  })

  it('should be valid when all fields are valid', async () => {
    const errors = await validate(dto)
    expect(errors.length).toEqual(0)
  })

  it('should fail when title is not provided', async () => {
    dto.title = ''
    const errors = await validate(dto)
    expect(errors.length).toBeGreaterThan(0)
  })

  it('should fail when title exceeds the maximum length', async () => {
    dto.title = 'a'.repeat(256)
    const errors = await validate(dto)
    expect(errors.length).toBeGreaterThan(0)
  })

  it('should be valid when optional field is not provided', async () => {
    dto.description = undefined
    const errors = await validate(dto)
    expect(errors.length).toEqual(0)
  })

  it('should fail when enum field receives an invalid value', async () => {
    dto.priority = 999 as TaskPriorityEnum
    const errors = await validate(dto)
    expect(errors.length).toBeGreaterThan(0)
  })

  it('should be valid when enum field is not provided (optional)', async () => {
    dto.priority = undefined
    const errors = await validate(dto)
    expect(errors.length).toEqual(0)
  })
})
```

### DTO Test Coverage Checklist

For every field in a DTO, write tests for:
- Valid value → `errors.length === 0`
- Missing required field → `errors.length > 0`
- Wrong type (e.g., number as string) → `errors.length > 0`
- Value exceeding max length → `errors.length > 0`
- Valid optional field absent → `errors.length === 0`
- Invalid enum value → `errors.length > 0`
- Valid enum values (one test per enum value) → `errors.length === 0`

---

## Rules

- Provide **all** use cases the controller injects, even if only a subset are tested
- `'ABILITY_FACTORY_INTERFACE'` uses a **string** token — it is not a Symbol
- `overrideGuard(PoliciesGuard)` must be called before `.compile()`
- Always assert both `toHaveBeenCalledWith(...)` and the return value wrapped in the Presenter
- Use `new PresenterClass(data)` in `expect(result).toEqual(...)` — never compare plain objects
- For controllers that set cookies or write to `Response`, mock `res` as `{ cookie: jest.fn() } as unknown as Response`
