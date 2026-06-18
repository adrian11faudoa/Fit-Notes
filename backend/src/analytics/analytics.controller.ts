// ================================================================
import { Controller, Get, Param, Query, UseGuards, Request } from '@nestjs/common';
import { ApiTags, ApiBearerAuth, ApiOperation, ApiQuery } from '@nestjs/swagger';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { PremiumGuard } from '../auth/guards/premium.guard';
import { AnalyticsService } from './analytics.service';

@ApiTags('analytics')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('analytics')
export class AnalyticsController {
  constructor(private readonly analytics: AnalyticsService) {}

  @Get('summary')
  @ApiOperation({ summary: 'Get overall stats summary for the current user' })
  getSummary(@Request() req) {
    return this.analytics.getSummary(req.user.id);
  }

  @Get('volume')
  @ApiOperation({ summary: 'Get volume series over time' })
  @ApiQuery({ name: 'days', required: false, example: 30 })
  getVolume(@Request() req, @Query('days') days = '30') {
    return this.analytics.getVolumeSeries(req.user.id, parseInt(days));
  }

  @Get('progress/:exerciseId')
  @ApiOperation({ summary: 'Get strength progression for a specific exercise' })
  @ApiQuery({ name: 'days', required: false, example: 90 })
  getProgress(
    @Request() req,
    @Param('exerciseId') exerciseId: string,
    @Query('days') days = '90',
  ) {
    return this.analytics.getExerciseProgress(req.user.id, exerciseId, parseInt(days));
  }

  @Get('muscles')
  @ApiOperation({ summary: 'Get muscle group volume distribution' })
  @ApiQuery({ name: 'days', required: false, example: 30 })
  getMuscles(@Request() req, @Query('days') days = '30') {
    return this.analytics.getMuscleDistribution(req.user.id, parseInt(days));
  }

  @Get('records')
  @ApiOperation({ summary: 'Get all personal records' })
  @ApiQuery({ name: 'exerciseId', required: false })
  getRecords(@Request() req, @Query('exerciseId') exerciseId?: string) {
    return this.analytics.getPersonalRecords(req.user.id, exerciseId);
  }

  @Get('insights')
  @UseGuards(PremiumGuard)
  @ApiOperation({ summary: 'Get AI-powered training insights (Premium only)' })
  getInsights(@Request() req) {
    return this.analytics.generateInsights(req.user.id);
  }
}

