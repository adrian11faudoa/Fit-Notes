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

