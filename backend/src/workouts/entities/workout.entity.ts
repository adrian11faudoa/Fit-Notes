// ================================================================
// src/workouts/entities/workout.entity.ts
// ================================================================
import {
  Entity, PrimaryGeneratedColumn, Column, ManyToOne, OneToMany,
  CreateDateColumn, UpdateDateColumn, DeleteDateColumn, JoinColumn, Index,
} from 'typeorm';
import { User } from '../../users/entities/user.entity';
import { WorkoutExercise } from './workout-exercise.entity';

@Entity('workouts')
@Index(['userId', 'startedAt'])
export class Workout {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column()
  userId: string;

  @ManyToOne(() => User, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'user_id' })
  user: User;

  @Column({ nullable: true })
  templateId: string;

  @Column({ length: 100 })
  name: string;

  @Column({ type: 'text', nullable: true })
  notes: string;

  @Column({ type: 'timestamptz' })
  startedAt: Date;

  @Column({ type: 'timestamptz', nullable: true })
  finishedAt: Date;

  @Column({ type: 'decimal', precision: 10, scale: 2, default: 0 })
  totalVolumeKg: number;

  @Column({ default: false })
  isCompleted: boolean;

  @Column({ default: false })
  isSynced: boolean;

  @OneToMany(() => WorkoutExercise, (we) => we.workout, { cascade: true })
  exercises: WorkoutExercise[];

  @CreateDateColumn({ type: 'timestamptz' })
  createdAt: Date;

  @UpdateDateColumn({ type: 'timestamptz' })
  updatedAt: Date;

  @DeleteDateColumn({ type: 'timestamptz' })
  deletedAt: Date;

  get durationSecs(): number | null {
    if (!this.finishedAt || !this.startedAt) return null;
    return Math.floor((this.finishedAt.getTime() - this.startedAt.getTime()) / 1000);
  }
}

// ================================================================
// src/workouts/entities/workout-exercise.entity.ts
// ================================================================
import {
  Entity, PrimaryGeneratedColumn, Column, ManyToOne, OneToMany, JoinColumn,
} from 'typeorm';
import { Exercise } from '../../exercises/exercise.entity';

@Entity('workout_exercises')
export class WorkoutExercise {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column()
  workoutId: string;

  @ManyToOne(() => Workout, (w) => w.exercises, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'workout_id' })
  workout: Workout;

  @Column()
  exerciseId: string;

  @ManyToOne(() => Exercise)
  @JoinColumn({ name: 'exercise_id' })
  exercise: Exercise;

  @Column({ default: 0 })
  sortOrder: number;

  @Column({ type: 'text', nullable: true })
  notes: string;

  @Column({ nullable: true })
  supersetGroup: number;

  @OneToMany(() => WorkoutSet, (s) => s.workoutExercise, { cascade: true })
  sets: WorkoutSet[];
}

// ================================================================
// src/workouts/entities/workout-set.entity.ts
// ================================================================
import { Entity, PrimaryGeneratedColumn, Column, ManyToOne, JoinColumn } from 'typeorm';

@Entity('sets')
export class WorkoutSet {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column()
  workoutExerciseId: string;

  @ManyToOne(() => WorkoutExercise, (we) => we.sets, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'workout_exercise_id' })
  workoutExercise: WorkoutExercise;

  @Column()
  setNumber: number;

  @Column({ length: 20, default: 'normal' })
  setType: string;  // warmup | normal | drop | failure

  @Column({ type: 'decimal', precision: 6, scale: 2, nullable: true })
  weightKg: number;

  @Column({ nullable: true })
  reps: number;

  @Column({ nullable: true })
  durationSecs: number;

  @Column({ type: 'decimal', precision: 7, scale: 3, nullable: true })
  distanceKm: number;

  @Column({ type: 'decimal', precision: 3, scale: 1, nullable: true })
  rpe: number;

  @Column({ default: false })
  isCompleted: boolean;

  @Column({ default: false })
  isPr: boolean;

  @Column({ type: 'text', nullable: true })
  notes: string;

  @Column({ type: 'timestamptz', default: () => 'NOW()' })
  loggedAt: Date;

  get estimated1RM(): number | null {
    if (!this.weightKg || !this.reps || this.reps <= 0) return null;
    if (this.reps === 1) return this.weightKg;
    return parseFloat((this.weightKg * (1 + this.reps / 30)).toFixed(2));
  }
}

// ================================================================
// src/workouts/entities/personal-record.entity.ts
// ================================================================
import {
  Entity, PrimaryGeneratedColumn, Column, CreateDateColumn, Unique,
} from 'typeorm';

@Entity('personal_records')
@Unique(['userId', 'exerciseId', 'recordType'])
export class PersonalRecord {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column()
  userId: string;

  @Column()
  exerciseId: string;

  @Column({ length: 20 })
  recordType: string;  // max_weight | max_reps | max_volume | max_1rm

  @Column({ type: 'decimal', precision: 10, scale: 2 })
  value: number;

  @Column({ nullable: true })
  setId: string;

  @Column({ nullable: true })
  workoutId: string;

  @Column({ type: 'timestamptz' })
  achievedAt: Date;

  @CreateDateColumn({ type: 'timestamptz' })
  createdAt: Date;
}

// ================================================================
// src/workouts/workouts.module.ts
// ================================================================
import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { WorkoutsController } from './workouts.controller';
import { WorkoutsService } from './workouts.service';
import { UserStreak } from '../users/entities/user-streak.entity';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      Workout, WorkoutExercise, WorkoutSet, PersonalRecord, UserStreak,
    ]),
  ],
  controllers: [WorkoutsController],
  providers: [WorkoutsService],
  exports: [WorkoutsService, TypeOrmModule],
})
export class WorkoutsModule {}

// ================================================================
// src/workouts/dto/workout-query.dto.ts
// ================================================================
import { IsOptional, IsBoolean, IsDateString, IsNumber, Min, Max } from 'class-validator';
import { Transform, Type } from 'class-transformer';

export class WorkoutQueryDto {
  @IsOptional() @IsDateString()
  from?: string;

  @IsOptional() @IsDateString()
  to?: string;

  @IsOptional() @Transform(({ value }) => value === 'true')
  @IsBoolean()
  isCompleted?: boolean;

  @IsOptional() @Type(() => Number) @IsNumber() @Min(1) @Max(100)
  limit?: number;

  @IsOptional() @Type(() => Number) @IsNumber() @Min(0)
  offset?: number;
}

// ================================================================
// src/workouts/dto/update-workout.dto.ts
// ================================================================
import { IsOptional, IsString, IsBoolean, IsNumber, IsDateString, MaxLength } from 'class-validator';

export class UpdateWorkoutDto {
  @IsOptional() @IsString() @MaxLength(100)
  name?: string;

  @IsOptional() @IsString()
  notes?: string;

  @IsOptional() @IsDateString()
  finishedAt?: string;

  @IsOptional() @IsBoolean()
  isCompleted?: boolean;

  @IsOptional() @IsNumber()
  totalVolumeKg?: number;
}
