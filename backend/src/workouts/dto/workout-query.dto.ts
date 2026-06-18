// src/workouts/dto/workout-query.dto.ts
import { IsOptional, IsBoolean, IsDateString, IsNumber, Min, Max } from 'class-validator';
import { Transform, Type } from 'class-transformer';

export class WorkoutQueryDto {
  @IsOptional() @IsDateString()
  from?: string;

  @IsOptional() @IsDateString()
  to?: string;

  @IsOptional()
  @Transform(({ value }) => value === 'true' || value === true)
  @IsBoolean()
  isCompleted?: boolean;

  @IsOptional() @Type(() => Number) @IsNumber() @Min(1) @Max(100)
  limit?: number;

  @IsOptional() @Type(() => Number) @IsNumber() @Min(0)
  offset?: number;
}
