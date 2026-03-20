---
description: Enforces presenter usage — controllers must never return domain entities directly, always wrap with a Presenter class.
paths:
  - 'src/adapters/controllers/**/*.controller.ts'
---

# Presenter Required

Controllers must **never** return domain entities directly. Every response must be wrapped in a Presenter class.

## Why

- Domain entities may contain internal fields (`private _status`, `userId`) that shouldn't be exposed
- Presenters define the API contract independently from domain shape
- `@ApiProperty()` decorators for Swagger belong on presenters, not entities
- Changing domain entities won't accidentally change the API response

## Correct Pattern

```typescript
// ✅ Single entity — wrap with `new Presenter(entity)`
const task = await this.createTaskUseCase.execute(dto, userId)
return new CreateTaskPresenter(task)

// ✅ List of entities — use static `fromList()` method
const tasks = await this.getListUseCase.execute({ ...dto, userId })
return GetListTasksPresenter.fromList(tasks)
```

## Wrong Pattern

```typescript
// ❌ Never return domain entity directly
return await this.createTaskUseCase.execute(dto, userId)

// ❌ Never return raw array of entities
return await this.getListUseCase.execute({ ...dto, userId })

// ❌ Never spread entity into plain object
const task = await this.useCase.execute(dto, userId)
return { ...task }
```

## Presenter Structure

Every presenter must:
1. Accept a domain entity in its constructor
2. Map entity fields to response fields in the constructor body
3. Have `@ApiProperty()` on each field for Swagger documentation
4. Include a static `fromList(entities)` method if used for list endpoints
