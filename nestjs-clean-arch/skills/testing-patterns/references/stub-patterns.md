# Stub Patterns

Stubs are reusable factory functions that return fully constructed domain entities. Place them in `test/stubs/`.

---

## When to Use Stubs vs Inline Data

| Situation | Use |
|---|---|
| Need a complete domain entity (all fields populated) | Stub function from `test/stubs/` |
| Need a partial object or plain data (e.g., a DTO payload) | Inline object literal in the test |
| Same entity needed in multiple test files | Stub function |
| Simple scalar input (userId, status, count) | Inline value in the test |
| Testing overrides / variant states (different status, role) | Stub function with `overrides` parameter |

---

## Task Stub

```typescript
// test/stubs/task.stub.ts
import {
  TaskEntity,
  TaskPriorityEnum,
  TaskStatusEnum,
} from '@domain/entities/task.entity'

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
```

---

## User Stub

```typescript
// test/stubs/user.stub.ts
import { RoleEnum, UserEntity } from '@domain/entities/user.entity'

export const createUserStub = (
  overrides: Partial<{ id: number; role: RoleEnum }> = {},
): UserEntity => {
  const now = new Date()
  return new UserEntity(
    overrides.id ?? 1,
    'user1',
    'hashed_password',
    overrides.role ?? RoleEnum.User,
    now,
    now,
  )
}
```

---

## Stub Function Signature Convention

Every stub follows this pattern:

```typescript
export const create[Entity]Stub = (
  overrides: Partial<{
    // List only the fields that tests commonly need to vary
    userId: number
    status: [Entity]StatusEnum
    role: RoleEnum
    id: number
  }> = {},
): [Entity]Entity => {
  const now = new Date()
  return new [Entity]Entity(
    overrides.id ?? DEFAULT_ID,
    overrides.userId ?? DEFAULT_USER_ID,
    DEFAULT_STRING_FIELD,
    overrides.status ?? [Entity]StatusEnum.DefaultValue,
    // ... remaining constructor args with fixed defaults
    now,
    now,
  )
}
```

Rules:
- Use `??` (nullish coalescing) not `||` for overrides — preserves `0` and `false` values
- Include only fields that tests need to control in `overrides`; fix the rest as sensible defaults
- Use `const now = new Date()` and reuse it for all date fields so `createdAt === updatedAt` in the stub

---

## Using Stubs in Tests

### Default stub (no overrides)

```typescript
const mockTask = createTaskStub()
jest.spyOn(taskRepository, 'findOneTask').mockResolvedValueOnce(mockTask)
```

### Stub with status override

```typescript
const mockPendingTask = createTaskStub({ status: TaskStatusEnum.Pending })
```

### Stub with userId override

```typescript
const mockTask = createTaskStub({ userId: 42 })
```

### Multiple stubs in a list

```typescript
const mockTasks = [
  createTaskStub(),
  createTaskStub({ status: TaskStatusEnum.Pending }),
  createTaskStub({ userId: 2 }),
]
```

### Admin user stub

```typescript
const mockAdminUser = createUserStub({ role: RoleEnum.Admin })
```

---

## Adding a New Stub

When adding a domain entity that will appear in multiple tests, create a stub file:

1. Create `test/stubs/[entity].stub.ts`
2. Import the domain entity class and all enums used in its constructor
3. Export a `create[Entity]Stub` function with an `overrides` parameter
4. Use fixed, readable defaults for all non-overridable fields (e.g., `'Task 1'`, `1`, `'Description 1'`)
5. Never import TypeORM entities or NestJS in stub files — stubs are pure domain objects

---

## Mock Files (`test/mocks/`)

For infrastructure service mocks (not stubs), place them in `test/mocks/[category]/`:

```typescript
// test/mocks/services/environment-config-service.mock.ts
import { type IJwtConfig } from '@domain/config/jwt.interface'

export const environmentConfigServiceMock: Partial<IJwtConfig> = {
  getJwtSecret: () => 'test-secret',
  getJwtExpirationTime: () => '1h',
  getJwtRefreshSecret: () => 'test-refresh-secret',
  getJwtRefreshExpirationTime: () => '7d',
}
```

Use mock files for:
- Infrastructure service configurations injected into services/strategies
- Environment config mocks shared across infrastructure tests

Use inline `useValue: { method: jest.fn() }` (in `TestingModule`) for:
- Repository methods mocked per use case test
- Use case methods mocked per controller test

---

## Inline Data Patterns

Use inline data (not stubs) for:

### DTO input objects

```typescript
const inputPayload = { title: 'Task 1' }
const inputDto: CreateTaskDto = { title: 'Task title', description: 'desc' }
```

### Simple type assertions

```typescript
const inputUserId = 1
const mockCount = 10
const mockUpdated = true
```

### Partial entity update payloads

```typescript
const inputUpdate: Partial<TaskEntity> = { title: 'New Title' }
```

### Response mocks

```typescript
const mockRes = {
  cookie: jest.fn(),
} as unknown as Response
```
