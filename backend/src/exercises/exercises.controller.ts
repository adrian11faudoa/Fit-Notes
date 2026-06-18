// ================================================================
import {
  Controller, Get, Post, Patch, Delete, Body, Param, Query,
  UseGuards, Request, HttpCode, HttpStatus,
} from '@nestjs/common';
import { ApiTags, ApiBearerAuth, ApiOperation, ApiQuery } from '@nestjs/swagger';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { ExercisesService } from './exercises.service';
import { CreateExerciseDto } from './dto/create-exercise.dto';
import { ExerciseQueryDto } from './dto/exercise-query.dto';

@ApiTags('exercises')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('exercises')
export class ExercisesController {
  constructor(private readonly service: ExercisesService) {}

  @Get()
  @ApiOperation({ summary: 'List exercises (built-in + user custom)' })
  findAll(@Request() req, @Query() query: ExerciseQueryDto) {
    return this.service.findAll(req.user.id, query);
  }

  @Get('categories')
  @ApiOperation({ summary: 'Get all exercise categories' })
  getCategories() {
    return this.service.getCategories();
  }

  @Get('muscles')
  @ApiOperation({ summary: 'Get all muscle groups' })
  getMuscles() {
    return this.service.getMuscles();
  }

  @Get(':id')
  @ApiOperation({ summary: 'Get exercise details' })
  findOne(@Param('id') id: string, @Request() req) {
    return this.service.findOne(id, req.user.id);
  }

  @Post()
  @ApiOperation({ summary: 'Create a custom exercise' })
  create(@Body() dto: CreateExerciseDto, @Request() req) {
    return this.service.create(dto, req.user.id);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Update a custom exercise' })
  update(@Param('id') id: string, @Body() dto: CreateExerciseDto, @Request() req) {
    return this.service.update(id, dto, req.user.id);
  }

  @Delete(':id')
  @HttpCode(HttpStatus.NO_CONTENT)
  @ApiOperation({ summary: 'Archive (soft delete) a custom exercise' })
  archive(@Param('id') id: string, @Request() req) {
    return this.service.archive(id, req.user.id);
  }
}

