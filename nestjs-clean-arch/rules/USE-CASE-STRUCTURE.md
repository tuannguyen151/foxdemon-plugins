---
description: Enforces use case structure — one class per file, single execute() method, Symbol-based injection, and domain-only imports.
paths:
  - 'src/use-cases/**/*.ts'
---

# Use Case Structure

Every file in `src/use-cases/` must follow these strict conventions.

## One File = One Class = One `execute()` Method

- Each use case file contains exactly **one** `@Injectable()` class
- The class has exactly **one** public method: `execute()`
- File naming: `[action]-[resource].use-case.ts` (e.g., `create-task.use-case.ts`)
- Class naming: `[Action][Resource]UseCase` (e.g., `CreateTaskUseCase`)

## Dependency Injection via Symbol Tokens

Inject repositories using the **Symbol constant**, not a string or class:

```typescript
// ✅ Correct — Symbol token
@Inject(ITaskRepository)
private readonly taskRepository: ITaskRepository

// ❌ Wrong — string token
@Inject('ITaskRepository')

// ❌ Wrong — concrete class
@Inject(TaskRepository)
```

## Import Rules

Use cases may **only** import from:

- `@domain/*` (entities, repository interfaces, service interfaces, exceptions, utils)
- `@nestjs/common` (only for `@Injectable()` and `@Inject()` decorators)

Use cases must **never** import from:

- `@infrastructure/*`
- `@adapters/*`
- `@modules/*`
- `typeorm`
- Any concrete implementation class

## Anti-Patterns to Avoid

- Multiple public methods → split into separate use case classes
- Business logic in private helpers that should be domain entity methods
- Direct database access (importing TypeORM Repository)
- Returning infrastructure objects instead of domain entities
