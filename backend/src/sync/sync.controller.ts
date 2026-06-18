// ================================================================
import {
  Controller, Post, Get, Body, Query, UseGuards, Request, HttpCode, HttpStatus,
} from '@nestjs/common';
import { ApiTags, ApiBearerAuth, ApiOperation } from '@nestjs/swagger';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { SyncService } from './sync.service';
import { Headers } from '@nestjs/common';

@ApiTags('sync')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('sync')
export class SyncController {
  constructor(private readonly syncService: SyncService) {}

  @Post('push')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Push local changes to cloud. Offline-first reconciliation.' })
  push(
    @Request() req,
    @Headers('x-device-id') deviceId: string,
    @Body() body: { changes: any[]; lastSyncAt?: string },
  ) {
    return this.syncService.push(
      req.user.id,
      deviceId ?? 'unknown',
      body.changes,
      body.lastSyncAt,
    );
  }

  @Get('pull')
  @ApiOperation({ summary: 'Pull server changes since last sync.' })
  pull(@Request() req, @Query('since') since: string) {
    return this.syncService.pull(req.user.id, since);
  }
}

