# Use Case Tests

Complete patterns for testing use cases in this project.

---

## Basic Setup: Single Repository

```typescript
import { Test, type TestingModule } from '@nestjs/testing'

import { createTaskStub } from 'test/stubs/task.stub'

import { ITaskRepository } from '@domain/repositories/task.repository.interface'

import { CreateTaskUseCase } from '@use-cases/tasks/create-task.use-case'

describe('CreateTaskUseCase', () => {
  let useCase: CreateTaskUseCase
  let taskRepository: ITaskRepository

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        CreateTaskUseCase,
        {
          provide: ITaskRepository,         // Symbol token — never a string
          useValue: {
            createTask: jest.fn(),
          },
        },
      ],
    }).compile()

    useCase = module.get<CreateTaskUseCase>(CreateTaskUseCase)
    taskRepository = module.get<ITaskRepository>(ITaskRepository)
  })

  it('should create a task', async () => {
    // Arrange
    const inputUserId = 1
    const inputPayload = { title: 'Task 1' }
    const mockTask = createTaskStub()

    jest.spyOn(taskRepository, 'createTask').mockResolvedValueOnce(mockTask)

    // Act
    const actualResult = await useCase.execute(inputPayload, inputUserId)

    // Assert
    expect(taskRepository.createTask).toHaveBeenCalledWith({
      ...inputPayload,
      userId: inputUserId,
      priority: TaskPriorityEnum.Medium,
    })
    expect(actualResult).toEqual(mockTask)
  })
})
```

---

## Setup: Multiple Dependencies (Repository + Exception + Service)

```typescript
import { Test, type TestingModule } from '@nestjs/testing'

import { RoleEnum, type UserEntity } from '@domain/entities/user.entity'
import { IException } from '@domain/exceptions/exceptions.interface'
import { IUserRepository } from '@domain/repositories/user.repository.interface'
import { IBcryptService } from '@domain/services/bcrypt.interface'
import { IJwtService } from '@domain/services/jwt.interface'

import { LoginUseCase } from '@use-cases/auth/login.use-case'

describe('LoginUseCase', () => {
  let useCase: LoginUseCase
  let userRepository: IUserRepository
  let bcryptService: IBcryptService
  let jwtService: IJwtService
  let exceptionsService: IException

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        LoginUseCase,
        {
          provide: IUserRepository,
          useValue: {
            getUserByUsername: jest.fn(),
            updateLastLogin: jest.fn(),
          },
        },
        {
          provide: IBcryptService,
          useValue: {
            compare: jest.fn(),
          },
        },
        {
          provide: IJwtService,
          useValue: {
            createToken: jest.fn(),
          },
        },
        {
          provide: IException,
          useValue: {
            badRequestException: jest.fn((err: { message: string }) => {
              throw new Error(err.message)
            }),
          },
        },
      ],
    }).compile()

    useCase = module.get<LoginUseCase>(LoginUseCase)
    userRepository = module.get<IUserRepository>(IUserRepository)
    bcryptService = module.get<IBcryptService>(IBcryptService)
    jwtService = module.get<IJwtService>(IJwtService)
    exceptionsService = module.get<IException>(IException)
  })
```

---

## Pattern: Successful Execution

```typescript
it('should successfully login and return tokens', async () => {
  // Arrange
  const inputPayload = { username: 'testuser', password: 'Password123!' }
  const mockUser = { id: 1, username: 'testuser', hashedPassword: 'hashed' } as UserEntity
  const accessExpiresAt = new Date()
  const refreshExpiresAt = new Date()

  jest.spyOn(userRepository, 'getUserByUsername').mockResolvedValueOnce(mockUser)
  jest.spyOn(bcryptService, 'compare').mockResolvedValueOnce(true)
  jest
    .spyOn(jwtService, 'createToken')
    .mockResolvedValueOnce({ token: 'mockAccessToken', expiresAt: accessExpiresAt })
    .mockResolvedValueOnce({ token: 'mockRefreshToken', expiresAt: refreshExpiresAt })
  jest.spyOn(userRepository, 'updateLastLogin').mockResolvedValueOnce(undefined)

  // Act
  const actualResult = await useCase.execute(inputPayload)

  // Assert
  expect(userRepository.getUserByUsername).toHaveBeenCalledWith(inputPayload.username)
  expect(bcryptService.compare).toHaveBeenCalledWith(inputPayload.password, mockUser.hashedPassword)
  expect(jwtService.createToken).toHaveBeenCalledTimes(2)
  expect(userRepository.updateLastLogin).toHaveBeenCalledWith(mockUser.id)
  expect(actualResult).toEqual({
    accessToken: 'mockAccessToken',
    accessExpiresAt,
    refreshToken: 'mockRefreshToken',
    refreshExpiresAt,
  })
})
```

---

## Pattern: Exception Throwing

Configure `IException` methods to actually throw in `beforeEach`, then assert using `rejects.toThrow`:

```typescript
// In beforeEach, after getting the service:
;(exceptionsService.notFoundException as unknown as jest.Mock)
  .mockImplementation((data: { message: string }) => {
    throw new Error(data.message)
  })

// In the test:
it('should throw when task not found', async () => {
  // Arrange
  const inputParams = { id: 99, userId: 1 }
  jest.spyOn(taskRepository, 'findOneTask').mockResolvedValueOnce(null)

  // Act + Assert
  await expect(useCase.execute(inputParams)).rejects.toThrow('Task not found')
  expect(taskRepository.findOneTask).toHaveBeenCalledWith(inputParams)
  expect(exceptionsService.notFoundException).toHaveBeenCalledWith({
    type: 'TaskNotFoundException',
    message: 'Task not found',
  })
})
```

---

## Pattern: List Query (Empty Result)

```typescript
it('should return an empty array when no tasks match', async () => {
  // Arrange
  const inputQuery = { userId: 1, status: TaskStatusEnum.Pending }
  jest.spyOn(taskRepository, 'findTasks').mockResolvedValueOnce([])

  // Act
  const actualResult = await useCase.execute(inputQuery)

  // Assert
  expect(actualResult).toEqual([])
  expect(taskRepository.findTasks).toHaveBeenCalledWith(inputQuery)
})
```

---

## Pattern: Multiple Items Returned

```typescript
it('should return a list of tasks', async () => {
  // Arrange
  const inputQuery = { userId: 1 }
  const mockTasks = [createTaskStub(), createTaskStub({ status: TaskStatusEnum.Pending })]
  jest.spyOn(taskRepository, 'findTasks').mockResolvedValueOnce(mockTasks)

  // Act
  const actualResult = await useCase.execute(inputQuery)

  // Assert
  expect(actualResult).toEqual(mockTasks)
  expect(taskRepository.findTasks).toHaveBeenCalledWith(inputQuery)
})
```

---

## Pattern: Boolean Return (Update / Delete)

```typescript
it('should update the task and return true', async () => {
  // Arrange
  const inputParams = { id: 1, userId: 1 }
  const inputPayload: Partial<TaskEntity> = { title: 'New Title' }

  jest.spyOn(taskRepository, 'findOneTask').mockResolvedValueOnce({} as TaskEntity)
  jest.spyOn(taskRepository, 'updateTask').mockResolvedValueOnce(true)

  // Act
  const actualResult = await useCase.execute(inputParams, inputPayload)

  // Assert
  expect(taskRepository.findOneTask).toHaveBeenCalledWith(inputParams)
  expect(taskRepository.updateTask).toHaveBeenCalledWith(inputParams, inputPayload)
  expect(actualResult).toBe(true)
})
```

---

## Pattern: Same Mock Called Multiple Times (chained `.mockResolvedValueOnce`)

When the same method is called multiple times in sequence with different return values, chain `mockResolvedValueOnce`:

```typescript
jest
  .spyOn(jwtService, 'createToken')
  .mockResolvedValueOnce({ token: 'access', expiresAt: new Date() })
  .mockResolvedValueOnce({ token: 'refresh', expiresAt: new Date() })
```

---

## Rules

- Only mock methods the use case **actually calls** — do not add extra `jest.fn()` for methods not called by the use case under test
- Every provider's `useValue` must list all methods the use case under test will invoke
- Use `mockResolvedValueOnce` for single-call mocks; chain for multi-call sequences
- Place `mockImplementation` for exception throwing in `beforeEach`, after `module.get`
- Import stubs from `test/stubs/`, never construct domain entities inline for complex objects
