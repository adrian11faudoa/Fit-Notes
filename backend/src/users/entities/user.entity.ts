// ================================================================
import {
  Entity, PrimaryGeneratedColumn, Column, CreateDateColumn,
  UpdateDateColumn, DeleteDateColumn, OneToMany, OneToOne,
} from 'typeorm';

@Entity('users')
export class User {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ unique: true, nullable: true })
  email: string;

  @Column({ length: 100, nullable: true })
  displayName: string;

  @Column({ nullable: true })
  avatarUrl: string;

  @Column({ length: 20, default: 'email' })
  authProvider: string;  // email | google | apple

  @Column({ nullable: true })
  providerId: string;

  @Column({ nullable: true, select: false })
  passwordHash: string;

  @Column({ default: false })
  isPremium: boolean;

  @Column({ length: 20, default: 'free' })
  subscriptionTier: string;  // free | pro_monthly | pro_yearly | lifetime

  @Column({ type: 'timestamptz', nullable: true })
  subscriptionExpiresAt: Date;

  @Column({ nullable: true })
  revenuecatUserId: string;

  @CreateDateColumn({ type: 'timestamptz' })
  createdAt: Date;

  @UpdateDateColumn({ type: 'timestamptz' })
  updatedAt: Date;

  @DeleteDateColumn({ type: 'timestamptz' })
  deletedAt: Date;
}

