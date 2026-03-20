# Complete Greenfield Example: Comment Entity

This reference walks through implementing a `Comment` entity from scratch, following all 12 steps of the greenfield workflow. Use this as a copy-paste-and-adapt template.

## Feature Specification

- **Entity:** Comment
- **Fields:** id, content (text), taskId (FK to tasks), userId (FK to users), createdAt, updatedAt
- **Relations:** belongs to a Task, belongs to a User
- **Use Cases:** CreateComment, GetListComments, DeleteComment
- **Authorization:** CASL subject `Comment` — regular users can create/read/delete their own

---

## Step 1: Domain Entity

**File:** `src/domain/entities/comment.entity.ts`

```typescript
/**
 * Represents a comment entity attached to a task.
 *
 * @property id - Unique identifier (readonly).
 * @property content - Comment text content.
 * @property taskId - ID of the task this comment belongs to.
 * @property userId - ID of the user who wrote this comment.
 * @property createdAt - Date when the comment was created (readonly).
 * @property updatedAt - Date when the comment was last updated (readonly).
 */
export class CommentEntity {
  constructor(
    public readonly id: number,
    public content: string,
    public taskId: number,
    public userId: number,
    public readonly createdAt: Date,
    public readonly updatedAt: Date,
  ) {}
}
```

---

## Step 2: Repository Interface

**File:** `src/domain/repositories/comment.repository.interface.ts`

```typescript
import { type CommentEntity } from '../entities/comment.entity'

export interface ISearchCommentsParams {
  taskId: number
  size?: number
}

export const ICommentRepository = Symbol('ICommentRepository')
export interface ICommentRepository {
  findComments(
    payload: ISearchCommentsParams & { userId?: number },
  ): Promise<CommentEntity[]>
  createComment(comment: Partial<CommentEntity>): Promise<CommentEntity>
  findOneComment(payload: {
    id: number
    userId: number
  }): Promise<CommentEntity | null>
  deleteComment(payload: { id: number; userId: number }): Promise<boolean>
}
```

---

## Step 3: Use Cases

### CreateCommentUseCase

**File:** `src/use-cases/comments/create-comment.use-case.ts`

```typescript
import { Inject, Injectable } from '@nestjs/common'

import { CommentEntity } from '@domain/entities/comment.entity'
import { ICommentRepository } from '@domain/repositories/comment.repository.interface'

@Injectable()
export class CreateCommentUseCase {
  constructor(
    @Inject(ICommentRepository)
    private readonly commentRepository: ICommentRepository,
  ) {}

  execute(
    dto: Pick<CommentEntity, 'content' | 'taskId'>,
    userId: number,
  ): Promise<CommentEntity> {
    return this.commentRepository.createComment({
      ...dto,
      userId,
    })
  }
}
```

### GetListCommentsUseCase

**File:** `src/use-cases/comments/get-list-comments.use-case.ts`

```typescript
import { Inject, Injectable } from '@nestjs/common'

import { CommentEntity } from '@domain/entities/comment.entity'
import {
  ICommentRepository,
  ISearchCommentsParams,
} from '@domain/repositories/comment.repository.interface'

@Injectable()
export class GetListCommentsUseCase {
  constructor(
    @Inject(ICommentRepository)
    private readonly commentRepository: ICommentRepository,
  ) {}

  execute(
    params: ISearchCommentsParams & { userId: number },
  ): Promise<CommentEntity[]> {
    return this.commentRepository.findComments(params)
  }
}
```

### DeleteCommentUseCase

**File:** `src/use-cases/comments/delete-comment.use-case.ts`

```typescript
import { Inject, Injectable } from '@nestjs/common'

import { ICommentRepository } from '@domain/repositories/comment.repository.interface'

@Injectable()
export class DeleteCommentUseCase {
  constructor(
    @Inject(ICommentRepository)
    private readonly commentRepository: ICommentRepository,
  ) {}

  execute(params: { id: number; userId: number }): Promise<boolean> {
    return this.commentRepository.deleteComment(params)
  }
}
```

---

## Step 4: TypeORM Entity

**File:** `src/infrastructure/databases/postgresql/entities/comment.entity.ts`

```typescript
import {
  Column,
  CreateDateColumn,
  Entity,
  Index,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
} from 'typeorm'

import { Task } from './task.entity'

@Entity('comments')
@Index('IDX_comments_task_id', ['taskId'])
@Index('IDX_comments_user_id', ['userId'])
export class Comment {
  @PrimaryGeneratedColumn({
    type: 'bigint',
    primaryKeyConstraintName: 'PK_comments_id',
  })
  public readonly id!: number

  @Column('text')
  public content!: string

  @Column('bigint', { name: 'task_id' })
  public taskId!: number

  @Column('bigint', { name: 'user_id' })
  public userId!: number

  @ManyToOne(() => Task, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'task_id' })
  public task?: Task

  @CreateDateColumn({ name: 'created_at' })
  public readonly createdAt!: Date

  @UpdateDateColumn({ name: 'updated_at' })
  public readonly updatedAt!: Date
}
```

---

## Step 5: Repository Implementation

**File:** `src/infrastructure/databases/postgresql/repositories/comment.repository.ts`

```typescript
import { Injectable } from '@nestjs/common'
import { InjectRepository } from '@nestjs/typeorm'

import { Repository } from 'typeorm'

import { CommentEntity } from '@domain/entities/comment.entity'
import {
  ICommentRepository,
  ISearchCommentsParams,
} from '@domain/repositories/comment.repository.interface'

import { Comment } from '../entities/comment.entity'

@Injectable()
export class CommentRepository implements ICommentRepository {
  constructor(
    @InjectRepository(Comment)
    private readonly commentRepository: Repository<Comment>,
  ) {}

  async findComments({
    taskId,
    size,
    userId,
  }: ISearchCommentsParams & { userId?: number }): Promise<CommentEntity[]> {
    const where: Record<string, unknown> = { taskId }
    if (userId !== undefined) {
      where.userId = userId
    }

    const comments = await this.commentRepository.find({
      where,
      take: size,
      order: { id: 'DESC' },
    })

    return comments.map((comment) => this.toEntity(comment))
  }

  async createComment(
    comment: Partial<CommentEntity>,
  ): Promise<CommentEntity> {
    const newComment = this.commentRepository.create(comment)
    const saved = await this.commentRepository.save(newComment)
    return this.toEntity(saved)
  }

  async findOneComment({
    id,
    userId,
  }: {
    id: number
    userId: number
  }): Promise<CommentEntity | null> {
    const comment = await this.commentRepository.findOne({
      where: { id, userId },
    })
    if (!comment) return null
    return this.toEntity(comment)
  }

  async deleteComment({
    id,
    userId,
  }: {
    id: number
    userId: number
  }): Promise<boolean> {
    const result = await this.commentRepository.delete({ id, userId })
    return (result.affected ?? 0) > 0
  }

  private toEntity(comment: Comment): CommentEntity {
    return new CommentEntity(
      comment.id,
      comment.content,
      comment.taskId,
      comment.userId,
      comment.createdAt,
      comment.updatedAt,
    )
  }
}
```

---

## Step 6: DTOs

### CreateCommentDto

**File:** `src/adapters/controllers/comments/dto/create-comment.dto.ts`

```typescript
import { ApiProperty } from '@nestjs/swagger'

import { IsNotEmpty, IsNumber, IsString, MaxLength } from 'class-validator'

export class CreateCommentDto {
  @ApiProperty({
    required: true,
    maxLength: 5000,
    description: 'Comment text content',
  })
  @IsNotEmpty()
  @IsString()
  @MaxLength(5000)
  content!: string

  @ApiProperty({
    required: true,
    description: 'ID of the task this comment belongs to',
  })
  @IsNotEmpty()
  @IsNumber()
  taskId!: number
}
```

### GetListCommentsDto

**File:** `src/adapters/controllers/comments/dto/get-list-comments.dto.ts`

```typescript
import { ApiProperty } from '@nestjs/swagger'

import { Type } from 'class-transformer'
import { IsNotEmpty, IsNumber, IsOptional, Max, Min } from 'class-validator'

export class GetListCommentsDto {
  @ApiProperty({
    required: true,
    description: 'ID of the task to get comments for',
  })
  @IsNotEmpty()
  @IsNumber()
  @Type(() => Number)
  taskId!: number

  @ApiProperty({
    required: false,
    description: 'Maximum number of comments to return',
    default: 20,
  })
  @IsOptional()
  @IsNumber()
  @Min(1)
  @Max(100)
  @Type(() => Number)
  size?: number
}
```

---

## Step 7: Presenters

### CreateCommentPresenter

**File:** `src/adapters/controllers/comments/presenters/create-comment.presenter.ts`

```typescript
import { ApiProperty } from '@nestjs/swagger'

import { CommentEntity } from '@domain/entities/comment.entity'

export class CreateCommentPresenter {
  @ApiProperty()
  id: number

  @ApiProperty()
  content: string

  @ApiProperty()
  taskId: number

  @ApiProperty()
  userId: number

  @ApiProperty()
  createdAt: Date

  constructor(comment: CommentEntity) {
    this.id = comment.id
    this.content = comment.content
    this.taskId = comment.taskId
    this.userId = comment.userId
    this.createdAt = comment.createdAt
  }
}
```

### GetListCommentsPresenter

**File:** `src/adapters/controllers/comments/presenters/get-list-comments.presenter.ts`

```typescript
import { ApiProperty } from '@nestjs/swagger'

import { CommentEntity } from '@domain/entities/comment.entity'

export class GetListCommentsPresenter {
  @ApiProperty()
  id: number

  @ApiProperty()
  content: string

  @ApiProperty()
  taskId: number

  @ApiProperty()
  userId: number

  @ApiProperty()
  createdAt: Date

  constructor(comment: CommentEntity) {
    this.id = comment.id
    this.content = comment.content
    this.taskId = comment.taskId
    this.userId = comment.userId
    this.createdAt = comment.createdAt
  }

  static fromList(comments: CommentEntity[]): GetListCommentsPresenter[] {
    return comments.map((comment) => new GetListCommentsPresenter(comment))
  }
}
```

---

## Step 8: Controller

**File:** `src/adapters/controllers/comments/comments.controller.ts`

```typescript
import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common'
import {
  ApiBearerAuth,
  ApiExtraModels,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiOperation,
  ApiResponse,
  ApiTags,
} from '@nestjs/swagger'

import { CreateCommentUseCase } from '@use-cases/comments/create-comment.use-case'
import { DeleteCommentUseCase } from '@use-cases/comments/delete-comment.use-case'
import { GetListCommentsUseCase } from '@use-cases/comments/get-list-comments.use-case'

import { CheckPolicies } from '../common/decorators/check-policies.decorator'
import {
  ApiCreatedResponseType,
  ApiResponseType,
} from '../common/decorators/swagger-response.decorator'
import { User } from '../common/decorators/user.decorator'
import { JwtAuthGuard } from '../common/guards/jwt-auth.guard'
import { PoliciesGuard } from '../common/guards/policies.guard'
import { CreateCommentDto } from './dto/create-comment.dto'
import { GetListCommentsDto } from './dto/get-list-comments.dto'
import { CreateCommentPresenter } from './presenters/create-comment.presenter'
import { GetListCommentsPresenter } from './presenters/get-list-comments.presenter'

@Controller('comments')
@ApiTags('Comments')
@ApiResponse({
  status: 401,
  description: 'No authorization token was found',
})
@ApiResponse({ status: 500, description: 'Internal error' })
@ApiResponse({ status: 403, description: 'Forbidden access' })
@UseGuards(JwtAuthGuard, PoliciesGuard)
export class CommentsController {
  constructor(
    private readonly createCommentUseCase: CreateCommentUseCase,
    private readonly getListCommentsUseCase: GetListCommentsUseCase,
    private readonly deleteCommentUseCase: DeleteCommentUseCase,
  ) {}

  @Get()
  @ApiExtraModels(GetListCommentsPresenter)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'List', description: 'List comments for a task' })
  @ApiResponseType(GetListCommentsPresenter, true)
  @CheckPolicies({ action: 'read', subject: 'Comment' })
  async findAll(
    @Query() queryParams: GetListCommentsDto,
    @User('id') userId: number,
  ) {
    const comments = await this.getListCommentsUseCase.execute({
      ...queryParams,
      userId,
    })

    return GetListCommentsPresenter.fromList(comments)
  }

  @Post()
  @ApiExtraModels(CreateCommentPresenter)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Create', description: 'Create a comment' })
  @ApiCreatedResponseType(CreateCommentPresenter, false)
  @ApiResponse({ status: 400, description: 'Bad request' })
  @CheckPolicies({ action: 'create', subject: 'Comment' })
  async create(
    @Body() createCommentDto: CreateCommentDto,
    @User('id') userId: number,
  ) {
    const comment = await this.createCommentUseCase.execute(
      {
        content: createCommentDto.content,
        taskId: createCommentDto.taskId,
      },
      userId,
    )

    return new CreateCommentPresenter(comment)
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

---

## Step 9: Module

**File:** `src/modules/comment.module.ts`

```typescript
import { Module } from '@nestjs/common'
import { TypeOrmModule } from '@nestjs/typeorm'

import { ICommentRepository } from '@domain/repositories/comment.repository.interface'

import { CreateCommentUseCase } from '@use-cases/comments/create-comment.use-case'
import { DeleteCommentUseCase } from '@use-cases/comments/delete-comment.use-case'
import { GetListCommentsUseCase } from '@use-cases/comments/get-list-comments.use-case'

import { CommentsController } from '@adapters/controllers/comments/comments.controller'

import { Comment } from '@infrastructure/databases/postgresql/entities/comment.entity'
import { CommentRepository } from '@infrastructure/databases/postgresql/repositories/comment.repository'
import { ExceptionsModule } from '@infrastructure/exceptions/exceptions.module'
import { CaslModule } from '@infrastructure/services/casl/casl.module'

@Module({
  imports: [TypeOrmModule.forFeature([Comment]), CaslModule, ExceptionsModule],
  controllers: [CommentsController],
  providers: [
    {
      provide: ICommentRepository,
      useClass: CommentRepository,
    },

    CreateCommentUseCase,
    GetListCommentsUseCase,
    DeleteCommentUseCase,
  ],
})
export class CommentsModule {}
```

### Register in AppModule

**File:** `src/app.module.ts` — add to imports:

```typescript
import { CommentsModule } from './modules/comment.module'

@Module({
  imports: [
    // ... existing imports
    TasksModule,
    CommentsModule, // ← Add this
  ],
})
export class AppModule { ... }
```

---

## Step 10: CASL Authorization

### Update TSubject

**File:** `src/domain/services/ability.interface.ts`

```typescript
export type TSubject = 'all' | 'Task' | 'Comment'
```

### Update CaslAbilityFactory

**File:** `src/infrastructure/services/casl/casl-ability.factory.ts`

Add rules for regular users inside the `else` block:

```typescript
if (user.role === RoleEnum.Admin) {
  can('manage', 'all')
} else {
  // Task permissions
  can('read', 'Task')
  can(['create', 'update'], 'Task')

  // Comment permissions
  can('read', 'Comment')
  can(['create', 'delete'], 'Comment')
}
```

---

## Step 11: Database Migration

Run inside the Docker container:

```bash
docker exec -it app-api npm run migration:generate --name=create-comments-table
docker exec -it app-api npm run migration:run
```

The generated migration will create the `comments` table with all columns and indexes.

---

## Step 12: Tests

### Stub File

**File:** `test/stubs/comment.stub.ts`

```typescript
import { CommentEntity } from '@domain/entities/comment.entity'

export const createCommentStub = (
  overrides: Partial<{
    id: number
    content: string
    taskId: number
    userId: number
  }> = {},
): CommentEntity => {
  const now = new Date()
  return new CommentEntity(
    overrides.id ?? 1,
    overrides.content ?? 'This is a test comment',
    overrides.taskId ?? 1,
    overrides.userId ?? 1,
    now,
    now,
  )
}
```

### Use Case Test: CreateCommentUseCase

**File:** `test/use-cases/comments/create-comment.use-case.spec.ts`

```typescript
import { Test, type TestingModule } from '@nestjs/testing'

import { createCommentStub } from 'test/stubs/comment.stub'

import { ICommentRepository } from '@domain/repositories/comment.repository.interface'

import { CreateCommentUseCase } from '@use-cases/comments/create-comment.use-case'

describe('CreateCommentUseCase', () => {
  let useCase: CreateCommentUseCase
  let commentRepository: ICommentRepository

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        CreateCommentUseCase,
        {
          provide: ICommentRepository,
          useValue: {
            createComment: jest.fn(),
          },
        },
      ],
    }).compile()

    useCase = module.get<CreateCommentUseCase>(CreateCommentUseCase)
    commentRepository = module.get<ICommentRepository>(ICommentRepository)
  })

  it('should create a comment', async () => {
    const inputUserId = 1
    const inputDto = { content: 'Great work!', taskId: 5 }
    const mockComment = createCommentStub({
      content: 'Great work!',
      taskId: 5,
      userId: 1,
    })

    jest
      .spyOn(commentRepository, 'createComment')
      .mockResolvedValueOnce(mockComment)

    const actualResult = await useCase.execute(inputDto, inputUserId)

    expect(commentRepository.createComment).toHaveBeenCalledWith({
      ...inputDto,
      userId: inputUserId,
    })
    expect(actualResult).toEqual(mockComment)
  })
})
```

### Use Case Test: GetListCommentsUseCase

**File:** `test/use-cases/comments/get-list-comments.use-case.spec.ts`

```typescript
import { Test, type TestingModule } from '@nestjs/testing'

import { createCommentStub } from 'test/stubs/comment.stub'

import { ICommentRepository } from '@domain/repositories/comment.repository.interface'

import { GetListCommentsUseCase } from '@use-cases/comments/get-list-comments.use-case'

describe('GetListCommentsUseCase', () => {
  let useCase: GetListCommentsUseCase
  let commentRepository: ICommentRepository

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        GetListCommentsUseCase,
        {
          provide: ICommentRepository,
          useValue: {
            findComments: jest.fn(),
          },
        },
      ],
    }).compile()

    useCase = module.get<GetListCommentsUseCase>(GetListCommentsUseCase)
    commentRepository = module.get<ICommentRepository>(ICommentRepository)
  })

  it('should return a list of comments for a task', async () => {
    const inputParams = { taskId: 1, userId: 1, size: 10 }
    const mockComments = [
      createCommentStub({ id: 1, taskId: 1 }),
      createCommentStub({ id: 2, taskId: 1, content: 'Another comment' }),
    ]

    jest
      .spyOn(commentRepository, 'findComments')
      .mockResolvedValueOnce(mockComments)

    const actualResult = await useCase.execute(inputParams)

    expect(commentRepository.findComments).toHaveBeenCalledWith(inputParams)
    expect(actualResult).toEqual(mockComments)
  })
})
```

### Use Case Test: DeleteCommentUseCase

**File:** `test/use-cases/comments/delete-comment.use-case.spec.ts`

```typescript
import { Test, type TestingModule } from '@nestjs/testing'

import { ICommentRepository } from '@domain/repositories/comment.repository.interface'

import { DeleteCommentUseCase } from '@use-cases/comments/delete-comment.use-case'

describe('DeleteCommentUseCase', () => {
  let useCase: DeleteCommentUseCase
  let commentRepository: ICommentRepository

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        DeleteCommentUseCase,
        {
          provide: ICommentRepository,
          useValue: {
            deleteComment: jest.fn(),
          },
        },
      ],
    }).compile()

    useCase = module.get<DeleteCommentUseCase>(DeleteCommentUseCase)
    commentRepository = module.get<ICommentRepository>(ICommentRepository)
  })

  it('should delete a comment and return true', async () => {
    const inputParams = { id: 1, userId: 1 }

    jest
      .spyOn(commentRepository, 'deleteComment')
      .mockResolvedValueOnce(true)

    const actualResult = await useCase.execute(inputParams)

    expect(commentRepository.deleteComment).toHaveBeenCalledWith(inputParams)
    expect(actualResult).toBe(true)
  })

  it('should return false when comment not found', async () => {
    const inputParams = { id: 999, userId: 1 }

    jest
      .spyOn(commentRepository, 'deleteComment')
      .mockResolvedValueOnce(false)

    const actualResult = await useCase.execute(inputParams)

    expect(commentRepository.deleteComment).toHaveBeenCalledWith(inputParams)
    expect(actualResult).toBe(false)
  })
})
```

### Controller Test

**File:** `test/adapters/controllers/comments/comments.controller.spec.ts`

```typescript
import { Test, type TestingModule } from '@nestjs/testing'

import { createCommentStub } from 'test/stubs/comment.stub'

import { CreateCommentUseCase } from '@use-cases/comments/create-comment.use-case'
import { DeleteCommentUseCase } from '@use-cases/comments/delete-comment.use-case'
import { GetListCommentsUseCase } from '@use-cases/comments/get-list-comments.use-case'

import { PoliciesGuard } from '@adapters/controllers/common/guards/policies.guard'
import { type CreateCommentDto } from '@adapters/controllers/comments/dto/create-comment.dto'
import { type GetListCommentsDto } from '@adapters/controllers/comments/dto/get-list-comments.dto'
import { CreateCommentPresenter } from '@adapters/controllers/comments/presenters/create-comment.presenter'
import { GetListCommentsPresenter } from '@adapters/controllers/comments/presenters/get-list-comments.presenter'
import { CommentsController } from '@adapters/controllers/comments/comments.controller'

describe('CommentsController', () => {
  let controller: CommentsController
  let createCommentUseCase: CreateCommentUseCase
  let getListCommentsUseCase: GetListCommentsUseCase
  let deleteCommentUseCase: DeleteCommentUseCase

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      controllers: [CommentsController],
      providers: [
        {
          provide: CreateCommentUseCase,
          useValue: {
            execute: jest.fn(),
          },
        },
        {
          provide: GetListCommentsUseCase,
          useValue: {
            execute: jest.fn(),
          },
        },
        {
          provide: DeleteCommentUseCase,
          useValue: {
            execute: jest.fn(),
          },
        },
        {
          provide: 'ABILITY_FACTORY_INTERFACE',
          useValue: {},
        },
      ],
    })
      .overrideGuard(PoliciesGuard)
      .useValue({ canActivate: () => true })
      .compile()

    controller = module.get<CommentsController>(CommentsController)
    createCommentUseCase =
      module.get<CreateCommentUseCase>(CreateCommentUseCase)
    getListCommentsUseCase =
      module.get<GetListCommentsUseCase>(GetListCommentsUseCase)
    deleteCommentUseCase =
      module.get<DeleteCommentUseCase>(DeleteCommentUseCase)
  })

  describe('findAll', () => {
    it('should call getListCommentsUseCase.execute and return presenters', async () => {
      const inputQuery: GetListCommentsDto = { taskId: 1, size: 10 }
      const inputUserId = 1
      const mockComments = [createCommentStub(), createCommentStub({ id: 2 })]

      jest
        .spyOn(getListCommentsUseCase, 'execute')
        .mockResolvedValue(mockComments)

      const actualResult = await controller.findAll(inputQuery, inputUserId)

      expect(getListCommentsUseCase.execute).toHaveBeenCalledWith({
        ...inputQuery,
        userId: inputUserId,
      })
      expect(actualResult).toEqual(
        mockComments.map(
          (comment) => new GetListCommentsPresenter(comment),
        ),
      )
    })
  })

  describe('create', () => {
    it('should call createCommentUseCase.execute and return presenter', async () => {
      const inputDto: CreateCommentDto = {
        content: 'Nice work!',
        taskId: 1,
      }
      const inputUserId = 1
      const mockComment = createCommentStub({ content: 'Nice work!' })

      jest
        .spyOn(createCommentUseCase, 'execute')
        .mockResolvedValue(mockComment)

      const actualResult = await controller.create(inputDto, inputUserId)

      expect(createCommentUseCase.execute).toHaveBeenCalledWith(
        {
          content: inputDto.content,
          taskId: inputDto.taskId,
        },
        inputUserId,
      )
      expect(actualResult).toEqual(new CreateCommentPresenter(mockComment))
    })
  })

  describe('remove', () => {
    it('should call deleteCommentUseCase.execute and return the result', async () => {
      const inputUserId = 1
      const inputId = 1

      jest.spyOn(deleteCommentUseCase, 'execute').mockResolvedValue(true)

      const actualResult = await controller.remove(inputUserId, inputId)

      expect(deleteCommentUseCase.execute).toHaveBeenCalledWith({
        id: inputId,
        userId: inputUserId,
      })
      expect(actualResult).toBe(true)
    })
  })
})
```

---

## Summary of Files Created

| Step | File | Layer |
|------|------|-------|
| 1 | `src/domain/entities/comment.entity.ts` | Domain |
| 2 | `src/domain/repositories/comment.repository.interface.ts` | Domain |
| 3a | `src/use-cases/comments/create-comment.use-case.ts` | Use Cases |
| 3b | `src/use-cases/comments/get-list-comments.use-case.ts` | Use Cases |
| 3c | `src/use-cases/comments/delete-comment.use-case.ts` | Use Cases |
| 4 | `src/infrastructure/databases/postgresql/entities/comment.entity.ts` | Infrastructure |
| 5 | `src/infrastructure/databases/postgresql/repositories/comment.repository.ts` | Infrastructure |
| 6a | `src/adapters/controllers/comments/dto/create-comment.dto.ts` | Adapters |
| 6b | `src/adapters/controllers/comments/dto/get-list-comments.dto.ts` | Adapters |
| 7a | `src/adapters/controllers/comments/presenters/create-comment.presenter.ts` | Adapters |
| 7b | `src/adapters/controllers/comments/presenters/get-list-comments.presenter.ts` | Adapters |
| 8 | `src/adapters/controllers/comments/comments.controller.ts` | Adapters |
| 9 | `src/modules/comment.module.ts` | Modules |
| 10a | `src/domain/services/ability.interface.ts` (update) | Domain |
| 10b | `src/infrastructure/services/casl/casl-ability.factory.ts` (update) | Infrastructure |
| 11 | `database/migrations/XXXX-create-comments-table.ts` (generated) | Database |
| 12a | `test/stubs/comment.stub.ts` | Tests |
| 12b | `test/use-cases/comments/create-comment.use-case.spec.ts` | Tests |
| 12c | `test/use-cases/comments/get-list-comments.use-case.spec.ts` | Tests |
| 12d | `test/use-cases/comments/delete-comment.use-case.spec.ts` | Tests |
| 12e | `test/adapters/controllers/comments/comments.controller.spec.ts` | Tests |
