// ================================================================
import { Entity, PrimaryGeneratedColumn, Column, CreateDateColumn } from 'typeorm';

@Entity('exercises')
export class Exercise {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ nullable: true })
  userId: string;  // null = built-in library

  @Column({ length: 150 })
  name: string;

  @Column({ length: 50 })
  category: string;

  @Column({ length: 50 })
  primaryMuscle: string;

  @Column({ type: 'text', array: true, default: [] })
  secondaryMuscles: string[];

  @Column({ length: 50, nullable: true })
  equipment: string;

  @Column({ length: 30, default: 'weight_reps' })
  exerciseType: string;  // weight_reps | bodyweight_reps | duration | distance | cardio

  @Column({ type: 'text', nullable: true })
  instructions: string;

  @Column({ nullable: true })
  imageUrl: string;

  @Column({ nullable: true })
  videoUrl: string;

  @Column({ default: false })
  isCustom: boolean;

  @Column({ default: false })
  isArchived: boolean;

  @CreateDateColumn({ type: 'timestamptz' })
  createdAt: Date;
}

