# CASL Authorization Pattern

> **Full content has moved to the standalone `casl-authorization` skill.**
> Use that skill for complete guidance on adding authorization to new entities.

## Quick Summary

| Layer | Responsibility |
|---|---|
| **CASL / PoliciesGuard** | Role-based coarse check: "is this role allowed to perform this action?" |
| **UseCase / Repository** | Ownership enforcement: "only access your own resources" — filter `WHERE userId = ?` |

## Files Involved

```
src/domain/services/ability.interface.ts          ← TAction, TSubject (add new subjects here)
src/infrastructure/services/casl/casl-ability.factory.ts  ← role-based rules
src/adapters/controllers/common/decorators/check-policies.decorator.ts  ← @CheckPolicies
src/adapters/controllers/common/guards/policies.guard.ts  ← PoliciesGuard
```

## Steps (Summary)

1. Add subject to `TSubject` in `ability.interface.ts`
2. Add rules in `casl-ability.factory.ts`
3. Apply `@CheckPolicies({ action, subject })` on controller endpoints
4. Import `CaslModule` in the feature module
5. Write ability factory tests

For complete implementation details, code examples, testing patterns, and common permission patterns, **activate the `casl-authorization` skill**.