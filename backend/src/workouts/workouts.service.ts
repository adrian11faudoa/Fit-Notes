// src/workouts/workouts.service.ts
import {
  Injectable,
  NotFoundException,
} from '@nestjs/common';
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
    @InjectRepository(Workout)
    private readonly workoutRepo: Repository<Workout>,
    @InjectRepository(PersonalRecord)
    private readonly prRepo: Repository<PersonalRecord>,
    @InjectRepository(UserStreak)
    private readonly streakRepo: Repository<UserStreak>,
    private readonly dataSource: DataSource,
  ) {}

  // ── List ──────────────────────────────────────────────────
  async findAll(userId: string, query: WorkoutQueryDto) {
    const qb = this.workoutRepo
      .createQueryBuilder('w')
      .where('w.userId = :userId AND w.deletedAt IS NULL', { userId })
      .orderBy('w.startedAt', 'DESC')
      .limit(query.limit ?? 20)
      .offset(query.offset ?? 0);

    if (query.from) qb.andWhere('w.startedAt >= :from', { from: query.from });
    if (query.to) qb.andWhere('w.startedAt <= :to', { to: query.to });
    if (query.isCompleted !== undefined) {
      qb.andWhere('w.isCompleted = :isCompleted', {
        isCompleted: query.isCompleted,
      });
    }

    const [workouts, total] = await qb.getManyAndCount();
    return {
      workouts,
      total,
      limit: query.limit ?? 20,
      offset: query.offset ?? 0,
    };
  }

  // ── Get one ───────────────────────────────────────────────
  async findOne(id: string, userId: string): Promise<Workout> {
    const workout = await this.workoutRepo.findOne({
      where: { id, userId },
      relations: [
        'exercises',
        'exercises.exercise',
        'exercises.sets',
      ],
      order: {
        exercises: { sortOrder: 'ASC' },
      },
    });
    if (!workout) throw new NotFoundException('Workout not found');
    return workout;
  }

  // ── Create ────────────────────────────────────────────────
  async create(dto: CreateWorkoutDto, userId: string): Promise<Workout> {
    const workout = this.workoutRepo.create({
      ...dto,
      userId,
      startedAt: dto.startedAt ?? new Date(),
      isCompleted: false,
      isSynced: false,
    });
    return this.workoutRepo.save(workout);
  }

  // ── Update ────────────────────────────────────────────────
  async update(
    id: string,
    dto: UpdateWorkoutDto,
    userId: string,
  ): Promise<Workout> {
    const workout = await this.findOne(id, userId);
    Object.assign(workout, dto);
    return this.workoutRepo.save(workout);
  }

  // ── Delete (soft) ─────────────────────────────────────────
  async remove(id: string, userId: string): Promise<void> {
    const workout = await this.findOne(id, userId);
    await this.workoutRepo.softRemove(workout);
  }

  // ── Complete ──────────────────────────────────────────────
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
            totalVolumeKg += Number(set.weightKg) * set.reps;
          }
        }
      }

      // Mark complete
      workout.isCompleted = true;
      workout.finishedAt = new Date();
      workout.totalVolumeKg = totalVolumeKg;
      workout.isSynced = false;
      await manager.save(Workout, workout);

      // Detect and save PRs
      const newPRs = await this._detectPRs(manager, workout, userId);

      // Update streak
      await this._updateStreak(manager, userId);

      return { workout, newPRs };
    });
  }

  // ── Get unsynced (for mobile sync) ────────────────────────
  async getUnsynced(userId: string): Promise<Workout[]> {
    return this.workoutRepo.find({
      where: { userId, isSynced: false, isCompleted: true },
      relations: ['exercises', 'exercises.sets'],
    });
  }

  async markSynced(ids: string[], userId: string): Promise<void> {
    if (ids.length === 0) return;
    await this.workoutRepo
      .createQueryBuilder()
      .update(Workout)
      .set({ isSynced: true })
      .where('id IN (:...ids) AND userId = :userId', { ids, userId })
      .execute();
  }

  // ── Private: PR detection ──────────────────────────────────
  private async _detectPRs(
    manager: any,
    workout: Workout,
    userId: string,
  ): Promise<any[]> {
    const newPRs: any[] = [];

    for (const we of workout.exercises) {
      for (const set of we.sets) {
        if (!set.isCompleted || !set.weightKg || !set.reps) continue;

        const weight = Number(set.weightKg);
        const reps = set.reps;
        const estimated1RM = reps === 1 ? weight : weight * (1 + reps / 30);

        const prChecks = [
          { type: 'max_weight', value: weight },
          { type: 'max_1rm', value: Math.round(estimated1RM * 100) / 100 },
        ];

        for (const check of prChecks) {
          const existing = await manager.findOne(PersonalRecord, {
            where: {
              userId,
              exerciseId: we.exerciseId,
              recordType: check.type,
            },
          });

          if (!existing || check.value > Number(existing.value)) {
            const previousValue = existing ? Number(existing.value) : null;

            // Upsert the PR
            await manager
              .createQueryBuilder()
              .insert()
              .into(PersonalRecord)
              .values({
                userId,
                exerciseId: we.exerciseId,
                recordType: check.type,
                value: check.value,
                setId: set.id,
                workoutId: workout.id,
                achievedAt: new Date(),
              })
              .orUpdate(
                ['value', 'set_id', 'workout_id', 'achieved_at'],
                ['user_id', 'exercise_id', 'record_type'],
              )
              .execute();

            // Flag the set
            await manager.update(WorkoutSet, set.id, { isPr: true });

            newPRs.push({
              exerciseId: we.exerciseId,
              exerciseName: we.exercise?.name ?? we.exerciseId,
              recordType: check.type,
              value: check.value,
              previousValue,
            });
          }
        }
      }
    }

    return newPRs;
  }

  // ── Private: streak tracking ──────────────────────────────
  private async _updateStreak(
    manager: any,
    userId: string,
  ): Promise<void> {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    let streak = await manager.findOne(UserStreak, {
      where: { userId },
    });

    if (!streak) {
      streak = manager.create(UserStreak, {
        userId,
        currentStreak: 0,
        longestStreak: 0,
      });
    }

    const lastDate: Date | null = streak.lastWorkoutDate
      ? new Date(streak.lastWorkoutDate)
      : null;

    if (lastDate) {
      lastDate.setHours(0, 0, 0, 0);
      const diffDays = Math.round(
        (today.getTime() - lastDate.getTime()) / (1000 * 60 * 60 * 24),
      );

      if (diffDays === 0) {
        // Already worked out today — no change
      } else if (diffDays === 1) {
        // Consecutive day
        streak.currentStreak += 1;
      } else {
        // Gap — reset streak
        streak.currentStreak = 1;
      }
    } else {
      // First ever workout
      streak.currentStreak = 1;
    }

    streak.longestStreak = Math.max(
      streak.longestStreak,
      streak.currentStreak,
    );
    streak.lastWorkoutDate = today;

    await manager.save(UserStreak, streak);
  }
}
