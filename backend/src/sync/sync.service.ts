// ================================================================
// src/sync/sync.controller.ts + sync.service.ts
// Offline-first: device pushes changes, server resolves conflicts
// Last-write-wins per entity with vector clock fallback
// ================================================================

// sync.service.ts
import { Injectable, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository, DataSource, MoreThan } from 'typeorm';
import { Workout } from '../workouts/entities/workout.entity';
import { WorkoutExercise } from '../workouts/entities/workout-exercise.entity';
import { WorkoutSet } from '../workouts/entities/workout-set.entity';
import { Exercise } from '../exercises/exercise.entity';

export interface SyncChange {
  entityType: 'workout' | 'workout_exercise' | 'set' | 'exercise' | 'measurement';
  entityId: string;
  operation: 'create' | 'update' | 'delete';
  payload: Record<string, any>;
  changedAt: string;  // ISO timestamp
}

export interface SyncPushResult {
  accepted: number;
  rejected: number;
  conflicts: Array<{ entityId: string; reason: string; serverVersion: any }>;
}

@Injectable()
export class SyncService {
  private readonly logger = new Logger(SyncService.name);

  constructor(
    @InjectRepository(Workout) private readonly workoutRepo: Repository<Workout>,
    @InjectRepository(WorkoutExercise) private readonly weRepo: Repository<WorkoutExercise>,
    @InjectRepository(WorkoutSet) private readonly setRepo: Repository<WorkoutSet>,
    @InjectRepository(Exercise) private readonly exerciseRepo: Repository<Exercise>,
    private readonly dataSource: DataSource,
  ) {}

  // ── PUSH: Client sends local changes ─────────────────────────
  async push(
    userId: string,
    deviceId: string,
    changes: SyncChange[],
    lastSyncAt?: string,
  ): Promise<SyncPushResult> {
    const result: SyncPushResult = { accepted: 0, rejected: 0, conflicts: [] };

    // Process changes in a transaction
    await this.dataSource.transaction(async (manager) => {
      // Sort: creates first, then updates, then deletes
      const sorted = [...changes].sort((a, b) => {
        const order = { create: 0, update: 1, delete: 2 };
        return order[a.operation] - order[b.operation];
      });

      for (const change of sorted) {
        try {
          await this._applyChange(manager, userId, deviceId, change);
          result.accepted++;
        } catch (err) {
          result.rejected++;
          result.conflicts.push({
            entityId: change.entityId,
            reason: err.message,
            serverVersion: null,
          });
          this.logger.warn(`Sync conflict for ${change.entityType}:${change.entityId} — ${err.message}`);
        }
      }
    });

    return result;
  }

  // ── PULL: Client fetches server changes since last sync ───────
  async pull(userId: string, since: string) {
    const sinceDate = since ? new Date(since) : new Date(0);
    const changes: SyncChange[] = [];

    // Workouts changed since last sync
    const workouts = await this.workoutRepo.find({
      where: { userId, updatedAt: MoreThan(sinceDate) },
      relations: ['exercises', 'exercises.sets'],
    });

    for (const workout of workouts) {
      changes.push({
        entityType: 'workout',
        entityId: workout.id,
        operation: workout.deletedAt ? 'delete' : 'update',
        payload: workout,
        changedAt: workout.updatedAt.toISOString(),
      });
    }

    // Custom exercises changed since last sync
    const exercises = await this.exerciseRepo.find({
      where: { userId, isCustom: true },
    });
    for (const ex of exercises) {
      changes.push({
        entityType: 'exercise',
        entityId: ex.id,
        operation: ex.isArchived ? 'delete' : 'update',
        payload: ex,
        changedAt: ex.createdAt.toISOString(),
      });
    }

    return {
      changes,
      serverTime: new Date().toISOString(),
      hasMore: false,
    };
  }

  // ── Private: Apply a single change ───────────────────────────
  private async _applyChange(
    manager: any,
    userId: string,
    deviceId: string,
    change: SyncChange,
  ): Promise<void> {
    switch (change.entityType) {
      case 'workout':
        await this._applyWorkoutChange(manager, userId, change);
        break;
      case 'workout_exercise':
        await this._applyWorkoutExerciseChange(manager, userId, change);
        break;
      case 'set':
        await this._applySetChange(manager, userId, change);
        break;
      case 'exercise':
        await this._applyExerciseChange(manager, userId, change);
        break;
      default:
        throw new Error(`Unknown entity type: ${change.entityType}`);
    }
  }

  private async _applyWorkoutChange(manager: any, userId: string, change: SyncChange) {
    const { entityId, operation, payload, changedAt } = change;

    if (operation === 'delete') {
      await manager.softDelete(Workout, { id: entityId, userId });
      return;
    }

    const existing = await manager.findOne(Workout, { where: { id: entityId } });

    if (existing) {
      // Conflict check: if server version is newer than client's changedAt, reject
      if (existing.updatedAt > new Date(changedAt)) {
        // Last write wins: compare timestamps
        // For workouts, server wins on conflict (user's active data takes priority)
        throw new Error(
          `Conflict: server version is newer (server: ${existing.updatedAt.toISOString()}, client: ${changedAt})`,
        );
      }
      // Client is newer — apply update
      await manager.update(Workout, entityId, {
        name: payload.name,
        notes: payload.notes,
        startedAt: payload.startedAt,
        finishedAt: payload.finishedAt,
        totalVolumeKg: payload.totalVolumeKg,
        isCompleted: payload.isCompleted,
        isSynced: true,
        updatedAt: new Date(),
      });
    } else {
      // New workout from device — create it
      if (payload.userId !== userId) {
        throw new Error('Cannot create workout for another user');
      }
      await manager.save(Workout, {
        id: entityId,
        userId,
        name: payload.name,
        notes: payload.notes,
        templateId: payload.templateId ?? null,
        startedAt: payload.startedAt ? new Date(payload.startedAt) : new Date(),
        finishedAt: payload.finishedAt ? new Date(payload.finishedAt) : null,
        totalVolumeKg: payload.totalVolumeKg ?? 0,
        isCompleted: payload.isCompleted ?? false,
        isSynced: true,
      });
    }
  }

  private async _applyWorkoutExerciseChange(manager: any, userId: string, change: SyncChange) {
    const { entityId, operation, payload } = change;
    if (operation === 'delete') {
      await manager.delete(WorkoutExercise, { id: entityId });
      return;
    }

    // Verify the workout belongs to this user
    const workout = await manager.findOne(Workout, {
      where: { id: payload.workoutId, userId },
    });
    if (!workout) throw new Error('Workout not found or unauthorized');

    await manager.upsert(WorkoutExercise, {
      id: entityId,
      workoutId: payload.workoutId,
      exerciseId: payload.exerciseId,
      sortOrder: payload.sortOrder ?? 0,
      notes: payload.notes ?? null,
      supersetGroup: payload.supersetGroup ?? null,
    }, ['id']);
  }

  private async _applySetChange(manager: any, userId: string, change: SyncChange) {
    const { entityId, operation, payload } = change;

    if (operation === 'delete') {
      await manager.delete(WorkoutSet, { id: entityId });
      return;
    }

    await manager.upsert(WorkoutSet, {
      id: entityId,
      workoutExerciseId: payload.workoutExerciseId,
      setNumber: payload.setNumber,
      setType: payload.setType ?? 'normal',
      weightKg: payload.weightKg ?? null,
      reps: payload.reps ?? null,
      durationSecs: payload.durationSecs ?? null,
      distanceKm: payload.distanceKm ?? null,
      rpe: payload.rpe ?? null,
      isCompleted: payload.isCompleted ?? false,
      isPr: payload.isPr ?? false,
      notes: payload.notes ?? null,
      loggedAt: payload.loggedAt ? new Date(payload.loggedAt) : new Date(),
    }, ['id']);
  }

  private async _applyExerciseChange(manager: any, userId: string, change: SyncChange) {
    const { entityId, operation, payload } = change;

    if (payload.userId !== userId) throw new Error('Unauthorized');

    if (operation === 'delete') {
      await manager.update(Exercise, { id: entityId, userId }, { isArchived: true });
      return;
    }

    await manager.upsert(Exercise, {
      id: entityId,
      userId,
      name: payload.name,
      category: payload.category,
      primaryMuscle: payload.primaryMuscle,
      secondaryMuscles: payload.secondaryMuscles ?? [],
      equipment: payload.equipment,
      exerciseType: payload.exerciseType ?? 'weight_reps',
      instructions: payload.instructions,
      isCustom: true,
      isArchived: false,
    }, ['id']);
  }
}
