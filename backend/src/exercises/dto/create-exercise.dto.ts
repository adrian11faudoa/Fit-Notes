// ================================================================
import {
  IsString, IsArray, IsOptional, IsEnum, MaxLength,
} from 'class-validator';
import { ApiProperty } from '@nestjs/swagger';

export enum ExerciseType {
  WEIGHT_REPS = 'weight_reps',
  BODYWEIGHT_REPS = 'bodyweight_reps',
  DURATION = 'duration',
  DISTANCE = 'distance',
  CARDIO = 'cardio',
}

export class CreateExerciseDto {
  @ApiProperty({ example: 'Dumbbell Skull Crusher' })
  @IsString() @MaxLength(150)
  name: string;

  @ApiProperty({ example: 'Arms' })
  @IsString()
  category: string;

  @ApiProperty({ example: 'Triceps' })
  @IsString()
  primaryMuscle: string;

  @ApiProperty({ example: ['Chest'] })
  @IsOptional() @IsArray() @IsString({ each: true })
  secondaryMuscles?: string[];

  @ApiProperty({ example: 'Dumbbell', required: false })
  @IsOptional() @IsString()
  equipment?: string;

  @ApiProperty({ enum: ExerciseType, default: ExerciseType.WEIGHT_REPS })
  @IsOptional() @IsEnum(ExerciseType)
  exerciseType?: ExerciseType;

  @ApiProperty({ required: false })
  @IsOptional() @IsString()
  instructions?: string;
}

export class ExerciseQueryDto {
  @IsOptional() @IsString() search?: string;
  @IsOptional() @IsString() category?: string;
  @IsOptional() @IsString() muscle?: string;
  @IsOptional() @IsString() equipment?: string;
  @IsOptional() @IsString() exerciseType?: string;
  @IsOptional() isCustom?: boolean;
  @IsOptional() limit?: number;
  @IsOptional() offset?: number;
}
