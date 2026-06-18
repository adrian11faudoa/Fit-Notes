// ================================================================
import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { SyncController } from './sync.controller';
import { Workout } from '../workouts/entities/workout.entity';
import { WorkoutExercise } from '../workouts/entities/workout-exercise.entity';
import { WorkoutSet } from '../workouts/entities/workout-set.entity';
import { Exercise } from '../exercises/exercise.entity';

@Module({
  imports: [TypeOrmModule.forFeature([Workout, WorkoutExercise, WorkoutSet, Exercise])],
  controllers: [SyncController],
  providers: [SyncService],
})
export class SyncModule {}
