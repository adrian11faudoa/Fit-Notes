// ================================================================
// src/workouts/workouts.controller.ts
// ================================================================

import {
  Controller, Get, Post, Patch, Delete, Body, Param,
  Query, UseGuards, Request, HttpCode, HttpStatus,
} from '@nestjs/common';
import { ApiTags, ApiBearerAuth, ApiOperation, ApiResponse } from '@nestjs/swagger';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { WorkoutsService } from './workouts.service';
import { CreateWorkoutDto } from './dto/create-workout.dto';
import { UpdateWorkoutDto } from './dto/update-workout.dto';
import { WorkoutQueryDto } from './dto/workout-query.dto';

@ApiTags('workouts')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('workouts')
export class WorkoutsController {
  constructor(private readonly workoutsService: WorkoutsService) {}

  @Get()
  @ApiOperation({ summary: 'Get all workouts for authenticated user' })
  findAll(@Request() req, @Query() query: WorkoutQueryDto) {
    return this.workoutsService.findAll(req.user.id, query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'Get a specific workout with all exercises and sets' })
  findOne(@Param('id') id: string, @Request() req) {
    return this.workoutsService.findOne(id, req.user.id);
  }

  @Post()
  @ApiOperation({ summary: 'Create a new workout session' })
  @ApiResponse({ status: 201, description: 'Workout created' })
  create(@Body() dto: CreateWorkoutDto, @Request() req) {
    return this.workoutsService.create(dto, req.user.id);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Update a workout (add sets, complete, etc.)' })
  update(@Param('id') id: string, @Body() dto: UpdateWorkoutDto, @Request() req) {
    return this.workoutsService.update(id, dto, req.user.id);
  }

  @Delete(':id')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({ summary: 'Delete a workout' })
  remove(@Param('id') id: string, @Request() req) {
    return this.workoutsService.remove(id, req.user.id);
  }

  @Post(':id/complete')
  @ApiOperation({ summary: 'Mark workout as complete and trigger PR detection' })
  complete(@Param('id') id: string, @Request() req) {
    return this.workoutsService.complete(id, req.user.id);
  }
}

// ================================================================
// src/workouts/workouts.service.ts
// ================================================================

import { Injectable, NotFoundException, ForbiddenException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository, DataSource } from 'typeorm';
import { Workout } from './entities/workout.entity';
import { WorkoutExercise } from './entities/workout-exercise.entity';
import { WorkoutSet } from './entities/workout-set.entity';
import { PersonalRecord } from './entities/personal-record.entity';
import { UserStreak } from '../users/entities/user-streak.entity';
import { CreateWorkoutDto } from './dto/create-workout.dto';
import { UpdateWorkoutDto } from './dto/update-workout.dto';
import { WorkoutQueryDto } from './dto/workout-query.dto';

@Injectable()
export class WorkoutsService {
  constructor(
    @InjectRepository(Workout) private readonly workoutRepo: Repository<Workout>,
    @InjectRepository(PersonalRecord) private readonly prRepo: Repository<PersonalRecord>,
    @InjectRepository(UserStreak) private readonly streakRepo: Repository<UserStreak>,
    private readonly dataSource: DataSource,
  ) {}

  async findAll(userId: string, query: WorkoutQueryDto) {
    const qb = this.workoutRepo
      .createQueryBuilder('w')
      .where('w.userId = :userId', { userId })
      .orderBy('w.startedAt', 'DESC')
      .limit(query.limit ?? 20)
      .offset(query.offset ?? 0);

    if (query.from) qb.andWhere('w.startedAt >= :from', { from: query.from });
    if (query.to) qb.andWhere('w.startedAt <= :to', { to: query.to });
    if (query.isCompleted !== undefined) {
      qb.andWhere('w.isCompleted = :isCompleted', { isCompleted: query.isCompleted });
    }

    const [workouts, total] = await qb.getManyAndCount();
    return { workouts, total, limit: query.limit ?? 20, offset: query.offset ?? 0 };
  }

  async findOne(id: string, userId: string) {
    const workout = await this.workoutRepo.findOne({
      where: { id, userId },
      relations: ['exercises', 'exercises.exercise', 'exercises.sets'],
      order: {
        exercises: { sortOrder: 'ASC' },
      },
    });
    if (!workout) throw new NotFoundException('Workout not found');
    return workout;
  }

  async create(dto: CreateWorkoutDto, userId: string) {
    const workout = this.workoutRepo.create({
      ...dto,
      userId,
      startedAt: dto.startedAt ?? new Date(),
      isCompleted: false,
    });
    return this.workoutRepo.save(workout);
  }

  async update(id: string, dto: UpdateWorkoutDto, userId: string) {
    const workout = await this.findOne(id, userId);
    Object.assign(workout, dto);
    return this.workoutRepo.save(workout);
  }

  async remove(id: string, userId: string) {
    const workout = await this.findOne(id, userId);
    await this.workoutRepo.remove(workout);
  }

  async complete(id: string, userId: string) {
    return this.dataSource.transaction(async (manager) => {
      const workout = await manager.findOne(Workout, {
        where: { id, userId },
        relations: ['exercises', 'exercises.sets'],
      });
      if (!workout) throw new NotFoundException('Workout not found');

      // Calculate total volume
      let totalVolumeKg = 0;
      for (const we of workout.exercises) {
        for (const set of we.sets) {
          if (set.isCompleted && set.weightKg && set.reps) {
            totalVolumeKg += set.weightKg * set.reps;
          }
        }
      }

      // Mark complete
      workout.isCompleted = true;
      workout.finishedAt = new Date();
      workout.totalVolumeKg = totalVolumeKg;
      await manager.save(workout);

      // Detect PRs
      const newPRs = await this._detectPRs(manager, workout, userId);

      // Update streak
      await this._updateStreak(manager, userId);

      return { workout, newPRs };
    });
  }

  private async _detectPRs(manager, workout: Workout, userId: string) {
    const newPRs: PersonalRecord[] = [];

    for (const we of workout.exercises) {
      for (const set of we.sets) {
        if (!set.isCompleted || !set.weightKg || !set.reps) continue;

        const estimated1RM = set.weightKg * (1 + set.reps / 30);
        const checks = [
          { type: 'max_weight', value: set.weightKg },
          { type: 'max_1rm', value: estimated1RM },
        ];

        for (const check of checks) {
          const existing = await manager.findOne(PersonalRecord, {
            where: { userId, exerciseId: we.exerciseId, recordType: check.type },
          });

          if (!existing || check.value > existing.value) {
            const pr = manager.create(PersonalRecord, {
              userId,
              exerciseId: we.exerciseId,
              recordType: check.type,
              value: check.value,
              setId: set.id,
              workoutId: workout.id,
              achievedAt: new Date(),
            });
            await manager.save(PersonalRecord, pr);
            // Mark the set as PR
            await manager.update(WorkoutSet, set.id, { isPr: true });
            newPRs.push(pr);
          }
        }
      }
    }
    return newPRs;
  }

  private async _updateStreak(manager, userId: string) {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    let streak = await manager.findOne(UserStreak, { where: { userId } });
    if (!streak) {
      streak = manager.create(UserStreak, { userId, currentStreak: 0, longestStreak: 0 });
    }

    const lastDate = streak.lastWorkoutDate;
    const yesterday = new Date(today);
    yesterday.setDate(yesterday.getDate() - 1);

    if (!lastDate || lastDate < yesterday) {
      // Reset or start streak
      streak.currentStreak = lastDate?.toDateString() === yesterday.toDateString() 
        ? streak.currentStreak + 1 : 1;
    }
    // Already worked out today — no change

    streak.longestStreak = Math.max(streak.longestStreak, streak.currentStreak);
    streak.lastWorkoutDate = today;
    await manager.save(streak);
  }
}

// ================================================================
// src/workouts/dto/create-workout.dto.ts
// ================================================================

import { IsString, IsOptional, IsDateString, IsUUID } from 'class-validator';
import { ApiProperty } from '@nestjs/swagger';

export class CreateWorkoutDto {
  @ApiProperty({ example: 'Push Day A' })
  @IsString()
  name: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  notes?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsUUID()
  templateId?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsDateString()
  startedAt?: Date;
}
