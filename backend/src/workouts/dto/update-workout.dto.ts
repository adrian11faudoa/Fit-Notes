// src/workouts/dto/update-workout.dto.ts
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
