// src/workouts/entities/workout-set.entity.ts
import { Entity, PrimaryGeneratedColumn, Column, ManyToOne, JoinColumn } from 'typeorm';
import { WorkoutExercise } from './workout-exercise.entity';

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
  setType: string; // warmup | normal | drop | failure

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
