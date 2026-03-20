---
name: testing-patterns
description: >
  Activates this skill when a developer asks to "write a test", "create unit test",
  "test a use case", "test a controller", "create stub", "add test for", "how to test",
  "write spec", "mock a repository", "mock a use case", or "set up a TestingModule".
  Provides the exact testing conventions, patterns, and file structures used in this NestJS
  Clean Architecture project so that all tests are consistent with the existing test suite.
---

# Testing Patterns

A complete guide to writing consistent, correct tests across all layers of this NestJS Clean Architecture project.

> For full TypeScript code examples, read the reference files:
> - **`references/use-case-tests.md`** — TestingModule setup, repository mocking, error-throwing patterns
> - **`references/controller-tests.md`** — PoliciesGuard override, DTO validation, presenter assertion
> - **`references/stub-patterns.md`** — Stub factory functions, overrides, when to use stubs vs inline data

---

## Test Location Convention

Mirror `src/` structure exactly inside `test/`:

| Source file | Test file |
|---|---|
| `src/use-cases/tasks/create-task.use-case.ts` | `test/use-cases/tasks/create-task.use-case.spec.ts` |
| `src/adapters/controllers/tasks/tasks.controller.ts` | `test/adapters/controllers/tasks/tasks.controller.spec.ts` |
| `src/adapters/controllers/tasks/dto/create-task.dto.ts` | `test/adapters/controllers/tasks/dto/create-task.dto.spec.ts` |
| `src/infrastructure/databases/postgresql/repositories/task.repository.ts` | `test/infrastructure/databases/postgresql/repositories/task.repository.spec.ts` |

Place stubs in `test/stubs/` and mock objects in `test/mocks/`.

---

## Three Test Types

### 1. Use Case Tests (`test/use-cases/`)

Test the business logic in isolation. Mock all repositories and services injected by the use case. Assert that:
- The correct repository methods are called with the correct arguments
- The use case returns the expected result
- Exceptions are thrown when preconditions fail

### 2. Controller Tests (`test/adapters/controllers/`)

Two subtypes exist:

**Controller method tests** (`[feature].controller.spec.ts`) — Mock all use cases, override `PoliciesGuard`, verify that the controller delegates to use cases correctly and wraps results in the correct Presenter.

**DTO validation tests** (`dto/[name].dto.spec.ts`) — Use `class-validator`'s `validate()` directly. No TestingModule needed.

### 3. Infrastructure Tests (`test/infrastructure/`)

Test repository implementations, services (bcrypt, jwt, casl), filters, interceptors, and strategies against real or mocked dependencies.

---

## Naming Conventions

### File naming
- Test files: `[name].spec.ts` (always `.spec.ts`, never `.test.ts`)
- Stubs: `test/stubs/[entity].stub.ts`
- Mocks: `test/mocks/[category]/[name].mock.ts`

### Variable naming inside tests

Use these prefixes consistently:

| Prefix | Purpose | Example |
|---|---|---|
| `input` | Input parameters passed to the method under test | `inputPayload`, `inputUserId` |
| `mock` | Pre-created stub or mock return value | `mockTask`, `mockUser` |
| `actual` | Actual return value from the method under test | `actualResult` |
| `expected` | Expected value for assertion | `expectedTasks` |

> Note: Existing tests in this project sometimes use plain `result` or `task` — prefer the prefixed naming for new tests.

### `describe` / `it` naming

```typescript
describe('CreateTaskUseCase', () => {         // Class name
  describe('execute', () => {                 // Method name (omit if only one public method)
    it('should create a task', async () => {  // "should <do something>"
    it('should throw when task not found', async () => {
```

---

## AAA Pattern: Arrange → Act → Assert

Structure every `it` block in three sections:

```typescript
it('should return a list of tasks', async () => {
  // Arrange
  const inputQuery = { userId: 1 }
  const mockTasks = [createTaskStub()]
  jest.spyOn(taskRepository, 'findTasks').mockResolvedValueOnce(mockTasks)

  // Act
  const actualResult = await useCase.execute(inputQuery)

  // Assert
  expect(taskRepository.findTasks).toHaveBeenCalledWith(inputQuery)
  expect(actualResult).toEqual(mockTasks)
})
```

Rules:
- Use `jest.spyOn(...).mockResolvedValueOnce(...)` for async mocks — `Once` prevents test bleed
- Use `mockResolvedValue(...)` (without `Once`) only when the same mock value is needed across multiple calls within a single test
- Place all `jest.spyOn` calls in the Arrange section, not in `beforeEach` (unless shared across all tests in the `describe` block)
- Never mix Assert logic into the Act section

---

## Quick Reference: What to Mock per Test Type

| Test type | Providers to mock | Guard override |
|---|---|---|
| Use case with repository | `{ provide: ITaskRepository, useValue: { method: jest.fn() } }` | Not needed |
| Use case with exception service | `{ provide: IException, useValue: { notFoundException: jest.fn() } }` + `mockImplementation` to throw | Not needed |
| Controller with use cases | `{ provide: CreateTaskUseCase, useValue: { execute: jest.fn() } }` for every use case | `overrideGuard(PoliciesGuard).useValue({ canActivate: () => true })` |
| Controller with CASL | `{ provide: 'ABILITY_FACTORY_INTERFACE', useValue: {} }` | Required |
| Auth controller (public routes) | Use cases only — no `PoliciesGuard` override needed | Not needed |
| DTO validation | None — call `validate(dto)` directly | Not applicable |

---

## `beforeEach` vs Per-Test Spy Setup

Use `beforeEach` to build the `TestingModule` and acquire service references. Set up `jest.spyOn` **inside each `it` block**, not in `beforeEach`, unless the same mock value applies to every test in the `describe` block.

```typescript
// ✅ Correct: spy in the test
it('should return a task', async () => {
  const mockTask = createTaskStub()
  jest.spyOn(taskRepository, 'findOneTask').mockResolvedValueOnce(mockTask)
  const actualResult = await useCase.execute({ id: 1, userId: 1 })
  expect(actualResult).toEqual(mockTask)
})

// ❌ Avoid: spy in beforeEach bleeds between tests
beforeEach(() => {
  jest.spyOn(taskRepository, 'findOneTask').mockResolvedValue(mockTask)
})
```

The exception: `mockImplementation` for exception-throwing services belongs in `beforeEach` because it applies to the entire `describe` block and does not set a return value.

---

## Describe Block Organization

Organize tests using nested `describe` blocks:

```typescript
describe('UpdateTaskUseCase', () => {           // outer: class name
  // TestingModule setup in beforeEach here

  describe('execute', () => {                   // inner: method name
    it('should update the task and return true', ...)
    it('should throw when task not found', ...)
  })
})
```

Use a single flat `describe` (no inner `describe('execute')`) when the class has only one public method and the test file is short. See `create-task.use-case.spec.ts` as an example of the flat style.

---

## Import Order Convention

Follow this import order in test files:

```typescript
// 1. NestJS testing utilities
import { Test, type TestingModule } from '@nestjs/testing'

// 2. Third-party (e.g., class-validator, express)
import { validate } from 'class-validator'

// 3. Test utilities (stubs, mocks) — path alias "test/"
import { createTaskStub } from 'test/stubs/task.stub'

// 4. Domain layer imports — @domain/*
import { TaskPriorityEnum } from '@domain/entities/task.entity'
import { ITaskRepository } from '@domain/repositories/task.repository.interface'

// 5. Use case imports — @use-cases/*
import { CreateTaskUseCase } from '@use-cases/tasks/create-task.use-case'

// 6. Adapter imports — @adapters/*
import { PoliciesGuard } from '@adapters/controllers/common/guards/policies.guard'
import { CreateTaskPresenter } from '@adapters/controllers/tasks/presenters/create-tasks.presenter'
import { TasksController } from '@adapters/controllers/tasks/tasks.controller'
```

---

## Exception Service Mocking

When a use case uses `IException` to throw domain exceptions, configure `mockImplementation` to actually throw during the test. Do this in `beforeEach` after acquiring the service reference:

```typescript
(exceptionsService.notFoundException as unknown as jest.Mock)
  .mockImplementation((data: { message: string }) => {
    throw new Error(data.message)
  })
```

Then assert with `rejects.toThrow(...)`:

```typescript
await expect(useCase.execute(payload)).rejects.toThrow('Task not found')
expect(exceptionsService.notFoundException).toHaveBeenCalledWith({
  type: 'TaskNotFoundException',
  message: 'Task not found',
})
```

---

## Symbol Tokens — Critical Rule

Repository and service interfaces are registered as **Symbol tokens**, not class tokens:

```typescript
// ✅ Correct — ITaskRepository is a Symbol
{ provide: ITaskRepository, useValue: { findTasks: jest.fn() } }

// ❌ Wrong — never use a string or a class as the token for domain interfaces
{ provide: 'ITaskRepository', useValue: { findTasks: jest.fn() } }
```

The only string token in this project is `'ABILITY_FACTORY_INTERFACE'` — this one intentionally uses a string.

Retrieve the instance using the same Symbol:

```typescript
taskRepository = module.get<ITaskRepository>(ITaskRepository)
```

---

## Infrastructure Tests

Infrastructure tests follow the same TestingModule approach but test concrete implementations:

### Repository implementation tests

```typescript
// test/infrastructure/databases/postgresql/repositories/task.repository.spec.ts
describe('TaskRepository', () => {
  let repository: TaskRepository
  let dataSource: DataSource

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        TaskRepository,
        {
          provide: getDataSourceToken(),
          useValue: mockDataSource,
        },
      ],
    }).compile()

    repository = module.get<TaskRepository>(TaskRepository)
  })
```

### Strategy tests

Strategies (e.g., `JwtStrategy`) require mocking the config service via the mock object in `test/mocks/services/`:

```typescript
import { environmentConfigServiceMock } from 'test/mocks/services/environment-config-service.mock'
```

---

## Common Mistakes to Avoid

| Mistake | Correct approach |
|---|---|
| `provide: 'ITaskRepository'` (string) | `provide: ITaskRepository` (Symbol) |
| `provide: TaskRepositoryImpl` (concrete class) | `provide: ITaskRepository` (interface Symbol) |
| Missing `'ABILITY_FACTORY_INTERFACE'` provider | Add `{ provide: 'ABILITY_FACTORY_INTERFACE', useValue: {} }` |
| Not overriding `PoliciesGuard` | Add `.overrideGuard(PoliciesGuard).useValue({ canActivate: () => true })` |
| `expect(result).toEqual(mockTask)` without Presenter | `expect(result).toEqual(new CreateTaskPresenter(mockTask))` |
| `mockResolvedValue` instead of `mockResolvedValueOnce` | Use `mockResolvedValueOnce` unless the same value is needed across multiple calls |
| `jest.spyOn` inside `beforeEach` for per-test behavior | Move `jest.spyOn` into each `it` block |
| Constructing domain entities inline | Import and call stub factory from `test/stubs/` |

---

## Presenter Assertions in Controller Tests

Wrap expected return values in the actual Presenter constructor — do not compare plain objects:

```typescript
expect(result).toEqual(new GetListTasksPresenter(mockTask))
expect(result).toEqual(tasks.map((task) => new GetListTasksPresenter(task)))
```

---

## Running Tests

All test commands run **inside the Docker container**:

```bash
# Run all tests
docker exec -it app-api npm run test

# Run with coverage
docker exec -it app-api npm run test:cov

# Watch a specific file during development
docker exec -it app-api npm run test:watch test/use-cases/tasks/create-task.use-case.spec.ts

# Run end-to-end tests
docker exec -it app-api npm run test:e2e
```

---

## Checklist for a New Test File

1. Place the file in `test/` mirroring the `src/` path
2. Import stubs from `test/stubs/[entity].stub.ts`
3. Build a `TestingModule` in `beforeEach` — one `TestingModule` per `describe` block
4. Provide only the dependencies the class under test actually injects
5. Use Symbol tokens for domain interface providers
6. Override `PoliciesGuard` in controller tests that use `@CheckPolicies`
7. Provide `'ABILITY_FACTORY_INTERFACE'` whenever `CaslAbilityFactory` is in the module's dependency tree
8. Follow AAA layout in every `it` block
9. Assert both the return value and the calls made to mocked dependencies
