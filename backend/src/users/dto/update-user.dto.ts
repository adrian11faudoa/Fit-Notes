// ================================================================
import { IsString, IsUrl, IsOptional, MaxLength } from 'class-validator';

export class UpdateUserDto {
  @IsOptional() @IsString() @MaxLength(50)
  displayName?: string;

  @IsOptional() @IsUrl()
  avatarUrl?: string;
}
