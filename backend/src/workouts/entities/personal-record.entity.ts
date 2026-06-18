// src/workouts/entities/personal-record.entity.ts
import {
  Entity, PrimaryGeneratedColumn, Column,
  CreateDateColumn, Unique,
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
  recordType: string; // max_weight | max_reps | max_volume | max_1rm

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
