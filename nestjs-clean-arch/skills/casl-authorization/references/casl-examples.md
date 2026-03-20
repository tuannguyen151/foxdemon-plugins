# CASL Examples — Adding Authorization for a `Comment` Entity

Complete, runnable examples for adding CASL authorization to a `Comment` entity.
Follow these patterns when adding authorization to any new entity.

---

## Step 1 — Update `ability.interface.ts`

File: `src/domain/services/ability.interface.ts`

```typescript
import { type UserEntity } from '@domain/entities/user.entity'

export type TAction = 'manage' | 'create' | 'read' | 'update' | 'delete'

// Add 'Comment' to the union
export type TSubject = 'all' | 'Task' | 'Comment'

export interface IPolicyHandler {
  action: TAction
  subject: TSubject
  field?: string
}

export const IAbilityFactory = Symbol('IAbilityFactory')
export interface IAbilityFactory<TAbility = unknown> {
  createForUser(user: UserEntity): TAbility
  can(ability: TAbility, policyHandler: IPolicyHandler): boolean
}
```

---

## Step 2 — Updated `casl-ability.factory.ts`

File: `src/infrastructure/services/casl/casl-ability.factory.ts`

```typescript
import { Injectable } from '@nestjs/common'

import {
  AbilityBuilder,
  type MongoAbility,
  createMongoAbility,
} from '@casl/ability'

import { RoleEnum, UserEntity } from '@domain/entities/user.entity'
import {
  IAbilityFactory,
  IPolicyHandler,
  TAction,
  TSubject,
} from '@domain/services/ability.interface'

export type TAppAbility = MongoAbility<[TAction, TSubject]>

@Injectable()
export class CaslAbilityFactory implements IAbilityFactory<TAppAbility> {
  createForUser(user: UserEntity): TAppAbility {
    const { can, build } = new AbilityBuilder<TAppAbility>(createMongoAbility)

    if (user.role === RoleEnum.Admin) {
      can('manage', 'all')
    } else {
      // Task permissions
      can('read', 'Task')
      can(['create', 'update'], 'Task')

      // Comment permissions — regular users cannot delete
      can('read', 'Comment')
      can(['create', 'update'], 'Comment')
    }

    return build()
  }

  can(
    ability: TAppAbility,
    { action, subject, field }: IPolicyHandler,
  ): boolean {
    return ability.can(action, subject, field)
  }
}
```

---

## Step 3 — Controller with `@CheckPolicies`

File: `src/adapters/controllers/comments/comments.controller.ts`

```typescript
import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common'
import {
  ApiBearerAuth,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiOperation,
  ApiResponse,
  ApiTags,
} from '@nestjs/swagger'

import { CreateCommentUseCase } from '@use-cases/comments/create-comment.use-case'
import { DeleteCommentUseCase } from '@use-cases/comments/delete-comment.use-case'
import { GetListCommentsUseCase } from '@use-cases/comments/get-list-comments.use-case'
import { UpdateCommentUseCase } from '@use-cases/comments/update-comment.use-case'

import { CheckPolicies } from '../common/decorators/check-policies.decorator'
import { User } from '../common/decorators/user.decorator'
import { JwtAuthGuard } from '../common/guards/jwt-auth.guard'
import { PoliciesGuard } from '../common/guards/policies.guard'
import { CreateCommentDto } from './dto/create-comment.dto'
import { GetListCommentsDto } from './dto/get-list-comments.dto'
import { UpdateCommentDto } from './dto/update-comment.dto'
import { CreateCommentPresenter } from './presenters/create-comment.presenter'
import { GetListCommentsPresenter } from './presenters/get-list-comments.presenter'

@Controller('comments')
@ApiTags('Comments')
@ApiResponse({ status: 401, description: 'No authorization token was found' })
@ApiResponse({ status: 403, description: 'Forbidden access' })
@ApiResponse({ status: 500, description: 'Internal error' })
@UseGuards(JwtAuthGuard, PoliciesGuard)
export class CommentsController {
  constructor(
    private readonly getListCommentsUseCase: GetListCommentsUseCase,
    private readonly createCommentUseCase: CreateCommentUseCase,
    private readonly updateCommentUseCase: UpdateCommentUseCase,
    private readonly deleteCommentUseCase: DeleteCommentUseCase,
  ) {}

  @Get()
  @ApiBearerAuth()
  @ApiOperation({ summary: 'List', description: 'List comments' })
  @CheckPolicies({ action: 'read', subject: 'Comment' })
  async findAll(
    @Query() dto: GetListCommentsDto,
    @User('id') userId: number,
  ) {
    const comments = await this.getListCommentsUseCase.execute({
      ...dto,
      userId,
    })
    return comments.map((c) => new GetListCommentsPresenter(c))
  }

  @Post()
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Create', description: 'Create a comment' })
  @ApiResponse({ status: 400, description: 'Bad request' })
  @CheckPolicies({ action: 'create', subject: 'Comment' })
  async create(
    @Body() dto: CreateCommentDto,
    @User('id') userId: number,
  ) {
    const comment = await this.createCommentUseCase.execute(dto, userId)
    return new CreateCommentPresenter(comment)
  }

  @Patch(':id')
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Update', description: 'Update a comment' })
  @ApiNotFoundResponse({ description: 'Comment not found' })
  @ApiOkResponse({ description: 'Comment updated' })
  @CheckPolicies({ action: 'update', subject: 'Comment' })
  async update(
    @User('id') userId: number,
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: UpdateCommentDto,
  ) {
    return this.updateCommentUseCase.execute({ id, userId }, dto)
  }

  @Delete(':id')
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Delete', description: 'Delete a comment' })
  @ApiNotFoundResponse({ description: 'Comment not found' })
  @ApiOkResponse({ description: 'Comment deleted' })
  @CheckPolicies({ action: 'delete', subject: 'Comment' })
  async remove(
    @User('id') userId: number,
    @Param('id', ParseIntPipe) id: number,
  ) {
    return this.deleteCommentUseCase.execute({ id, userId })
  }
}
```

> **Note on `@Delete`:** Regular users cannot delete (`delete` permission is not granted in the factory). Only `Admin` passes the guard. The use case still receives `userId` for ownership validation on the DB query.

---

## Step 4 — Feature Module

File: `src/modules/comment.module.ts`

```typescript
import { Module } from '@nestjs/common'
import { TypeOrmModule } from '@nestjs/typeorm'

import { ICommentRepository } from '@domain/repositories/comment.repository.interface'

import { CreateCommentUseCase } from '@use-cases/comments/create-comment.use-case'
import { DeleteCommentUseCase } from '@use-cases/comments/delete-comment.use-case'
import { GetListCommentsUseCase } from '@use-cases/comments/get-list-comments.use-case'
import { UpdateCommentUseCase } from '@use-cases/comments/update-comment.use-case'

import { CommentsController } from '@adapters/controllers/comments/comments.controller'

import { Comment } from '@infrastructure/databases/postgresql/entities/comment.entity'
import { CommentRepository } from '@infrastructure/databases/postgresql/repositories/comment.repository'
import { CaslModule } from '@infrastructure/services/casl/casl.module'
import { ExceptionsModule } from '@infrastructure/exceptions/exceptions.module'

@Module({
  imports: [
    TypeOrmModule.forFeature([Comment]),
    CaslModule,          // required for PoliciesGuard to inject IAbilityFactory
    ExceptionsModule,
  ],
  controllers: [CommentsController],
  providers: [
    { provide: ICommentRepository, useClass: CommentRepository },
    GetListCommentsUseCase,
    CreateCommentUseCase,
    UpdateCommentUseCase,
    DeleteCommentUseCase,
  ],
})
export class CommentsModule {}
```

---

## Step 5 — Complete Ability Factory Test

File: `test/infrastructure/services/casl/casl-ability.factory.spec.ts`

```typescript
import { Test, type TestingModule } from '@nestjs/testing'

import { createUserStub } from 'test/stubs/user.stub'

import { RoleEnum } from '@domain/entities/user.entity'

import { CaslAbilityFactory } from '@infrastructure/services/casl/casl-ability.factory'

describe('CaslAbilityFactory', () => {
  let factory: CaslAbilityFactory

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [CaslAbilityFactory],
    }).compile()

    factory = module.get<CaslAbilityFactory>(CaslAbilityFactory)
  })

  it('should be defined', () => {
    expect(factory).toBeDefined()
  })

  describe('Admin user', () => {
    it('should allow manage all', () => {
      const ability = factory.createForUser(createUserStub({ role: RoleEnum.Admin }))
      expect(factory.can(ability, { action: 'manage', subject: 'all' })).toBe(true)
    })

    it('should allow read Task', () => {
      const ability = factory.createForUser(createUserStub({ role: RoleEnum.Admin }))
      expect(factory.can(ability, { action: 'read', subject: 'Task' })).toBe(true)
    })

    it('should allow delete Task', () => {
      const ability = factory.createForUser(createUserStub({ role: RoleEnum.Admin }))
      expect(factory.can(ability, { action: 'delete', subject: 'Task' })).toBe(true)
    })

    it('should allow read Comment', () => {
      const ability = factory.createForUser(createUserStub({ role: RoleEnum.Admin }))
      expect(factory.can(ability, { action: 'read', subject: 'Comment' })).toBe(true)
    })

    it('should allow delete Comment', () => {
      const ability = factory.createForUser(createUserStub({ role: RoleEnum.Admin }))
      expect(factory.can(ability, { action: 'delete', subject: 'Comment' })).toBe(true)
    })
  })

  describe('Regular user — Task', () => {
    it('should allow read Task', () => {
      const ability = factory.createForUser(createUserStub())
      expect(factory.can(ability, { action: 'read', subject: 'Task' })).toBe(true)
    })

    it('should allow create Task', () => {
      const ability = factory.createForUser(createUserStub())
      expect(factory.can(ability, { action: 'create', subject: 'Task' })).toBe(true)
    })

    it('should allow update Task', () => {
      const ability = factory.createForUser(createUserStub())
      expect(factory.can(ability, { action: 'update', subject: 'Task' })).toBe(true)
    })

    it('should NOT allow delete Task', () => {
      const ability = factory.createForUser(createUserStub())
      expect(factory.can(ability, { action: 'delete', subject: 'Task' })).toBe(false)
    })

    it('should NOT allow manage all', () => {
      const ability = factory.createForUser(createUserStub())
      expect(factory.can(ability, { action: 'manage', subject: 'all' })).toBe(false)
    })
  })

  describe('Regular user — Comment', () => {
    it('should allow read Comment', () => {
      const ability = factory.createForUser(createUserStub())
      expect(factory.can(ability, { action: 'read', subject: 'Comment' })).toBe(true)
    })

    it('should allow create Comment', () => {
      const ability = factory.createForUser(createUserStub())
      expect(factory.can(ability, { action: 'create', subject: 'Comment' })).toBe(true)
    })

    it('should allow update Comment', () => {
      const ability = factory.createForUser(createUserStub())
      expect(factory.can(ability, { action: 'update', subject: 'Comment' })).toBe(true)
    })

    it('should NOT allow delete Comment', () => {
      const ability = factory.createForUser(createUserStub())
      expect(factory.can(ability, { action: 'delete', subject: 'Comment' })).toBe(false)
    })
  })
})
```

---

## Common Permission Patterns

### Pattern A — Full CRUD for regular users (trust the repository layer for ownership)

```typescript
// casl-ability.factory.ts
can('read', 'Comment')
can(['create', 'read', 'update', 'delete'], 'Comment')
```

Use when ownership is strictly enforced at the DB level on every query.

### Pattern B — Admin-only delete (most common)

```typescript
// casl-ability.factory.ts — in the else block
can('read', 'Comment')
can(['create', 'update'], 'Comment')
// delete is omitted — only Admin (manage all) can delete
```

### Pattern C — Read-only for regular users (e.g., announcements, catalog)

```typescript
// casl-ability.factory.ts — in the else block
can('read', 'Announcement')
// create/update/delete are omitted
```

### Pattern D — No access for regular users (admin-only resource)

```typescript
// casl-ability.factory.ts — in the else block
// Simply add no rules for the subject.
// Any route with @CheckPolicies({ action: '...', subject: 'AuditLog' }) will deny regular users.
```

### Pattern E — Multiple subjects at once

```typescript
can('read', ['Task', 'Comment', 'Announcement'])
can(['create', 'update'], ['Task', 'Comment'])
```

CASL accepts arrays for both actions and subjects.

---

## Troubleshooting

| Symptom | Likely cause |
|---------|-------------|
| 403 on every request for all users | `CaslModule` not imported in feature module |
| 403 for admin users | `can('manage', 'all')` missing or wrong role check |
| Guard allows all requests (no 403 ever) | `@CheckPolicies` not applied on route, or `PoliciesGuard` not in `@UseGuards` |
| TypeScript error on `subject` | New subject string not added to `TSubject` union |
| DI error: `IAbilityFactory` not found | `CaslModule` not in `imports` of the feature module |
