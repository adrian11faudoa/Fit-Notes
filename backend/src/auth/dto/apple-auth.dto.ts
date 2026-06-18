// src/auth/dto/apple-auth.dto.ts
import { IsString, IsOptional } from 'class-validator';
import { ApiProperty } from '@nestjs/swagger';

export class AppleAuthDto {
  @ApiProperty()
  @IsString()
  identityToken: string;

  @ApiProperty()
  @IsString()
  authorizationCode: string;

  @IsOptional()
  @IsString()
  firstName?: string;

  @IsOptional()
  @IsString()
  lastName?: string;

  @IsOptional()
  @IsString()
  deviceId?: string;
}
