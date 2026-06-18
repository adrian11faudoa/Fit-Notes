// src/auth/dto/google-auth.dto.ts
import { IsString, IsOptional } from 'class-validator';
import { ApiProperty } from '@nestjs/swagger';

export class GoogleAuthDto {
  @ApiProperty()
  @IsString()
  idToken: string;

  @IsOptional()
  @IsString()
  deviceId?: string;
}
