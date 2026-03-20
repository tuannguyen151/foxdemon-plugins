---
description: Enforces thin controllers — no business logic, must delegate to use cases, must use presenters and authorization decorators.
paths:
  - 'src/adapters/controllers/**/*.controller.ts'
---

# Thin Controller Rule

Controllers in `src/adapters/controllers/` are HTTP adapters only. They receive requests, delegate to use cases, and return presenters. **No business logic.**

## Controller Responsibilities (Only These)

1. **Receive** the HTTP request (params, query, body, user)
2. **Delegate** to a use case's `execute()` method
3. **Return** a Presenter instance (never a raw domain entity)

## Forbidden in Controllers

- `if/else` business logic (move to use case)
- Direct repository access (must go through use case)
- Data transformation beyond DTO → use case input
- Error handling logic (use exception filters)
- Database queries of any kind

## Required Decorators

Every protected controller must have:

```typescript
@UseGuards(JwtAuthGuard, PoliciesGuard)  // on the class
```

Every protected endpoint must have:

```typescript
@CheckPolicies({ action: 'read', subject: 'Task' })  // on each method
```

Use `@User('id')` to extract userId from JWT — never parse the token manually.

## Pattern

```typescript
@Get()
@CheckPolicies({ action: 'read', subject: 'Task' })
async findAll(@Query() dto: GetListDto, @User('id') userId: number) {
  const results = await this.getListUseCase.execute({ ...dto, userId })
  return GetListPresenter.fromList(results)  // Always wrap with presenter
}
```
