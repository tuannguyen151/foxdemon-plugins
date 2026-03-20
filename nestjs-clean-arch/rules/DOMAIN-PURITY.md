---
description: Enforces domain layer purity — no framework or ORM imports allowed in src/domain/.
paths:
  - 'src/domain/**/*.ts'
---

# Domain Layer Purity

The domain layer (`src/domain/`) must contain **pure TypeScript only**. It is the core of the application and must have zero dependencies on frameworks, ORMs, or external libraries.

## Forbidden Imports

Never import from these packages in any file under `src/domain/`:

- `@nestjs/*` (no `@Injectable`, `@Inject`, `@Module`, etc.)
- `typeorm` (no `@Entity`, `@Column`, `Repository`, etc.)
- `class-validator` (no `@IsString`, `@IsNotEmpty`, etc.)
- `class-transformer` (no `@Expose`, `@Transform`, etc.)
- `@nestjs/swagger` (no `@ApiProperty`, etc.)

## What Belongs in Domain

- **Entities**: Plain classes with `readonly` id/timestamps, getters, and business methods
- **Repository interfaces**: `Symbol` constant + `interface` — no concrete implementations
- **Service interfaces**: Contract definitions only
- **Enums**: Exported from entity files
- **Exceptions**: Custom error classes extending `Error`
- **Utils**: Pure functions with no side effects
- **Config interfaces**: Type definitions only

## If Tempted to Add a Framework Import

| Need                     | Wrong (framework)          | Correct (pure domain)           |
| ------------------------ | -------------------------- | ------------------------------- |
| Dependency injection     | `@Injectable()`            | Define interface, inject in module layer |
| Validation               | `class-validator` decorators | Validate in DTO (adapters layer) |
| Database mapping         | `@Column()`, `@Entity()`  | Define in infrastructure layer  |
| Swagger docs             | `@ApiProperty()`           | Define in presenters (adapters layer) |
