// ================================================================
// src/workouts/workouts.controller.ts
// ================================================================

import {
  Controller, Get, Post, Patch, Delete, Body, Param,
  Query, UseGuards, Request, HttpCode, HttpStatus,
} from '@nestjs/common';
import { ApiTags, ApiBearerAuth, ApiOperation, ApiResponse } from '@nestjs/swagger';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { WorkoutsService } from './workouts.service';
import { CreateWorkoutDto } from './dto/create-workout.dto';
import { UpdateWorkoutDto } from './dto/update-workout.dto';
import { WorkoutQueryDto } from './dto/workout-query.dto';

@ApiTags('workouts')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('workouts')
export class WorkoutsController {
  constructor(private readonly workoutsService: WorkoutsService) {}

  @Get()
  @ApiOperation({ summary: 'Get all workouts for authenticated user' })
  findAll(@Request() req, @Query() query: WorkoutQueryDto) {
    return this.workoutsService.findAll(req.user.id, query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'Get a specific workout with all exercises and sets' })
  findOne(@Param('id') id: string, @Request() req) {
    return this.workoutsService.findOne(id, req.user.id);
  }

  @Post()
  @ApiOperation({ summary: 'Create a new workout session' })
  @ApiResponse({ status: 201, description: 'Workout created' })
  create(@Body() dto: CreateWorkoutDto, @Request() req) {
    return this.workoutsService.create(dto, req.user.id);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Update a workout (add sets, complete, etc.)' })
  update(@Param('id') id: string, @Body() dto: UpdateWorkoutDto, @Request() req) {
    return this.workoutsService.update(id, dto, req.user.id);
  }

  @Delete(':id')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({ summary: 'Delete a workout' })
  remove(@Param('id') id: string, @Request() req) {
    return this.workoutsService.remove(id, req.user.id);
  }

  @Post(':id/complete')
  @ApiOperation({ summary: 'Mark workout as complete and trigger PR detection' })
  complete(@Param('id') id: string, @Request() req) {
    return this.workoutsService.complete(id, req.user.id);
  }
}

