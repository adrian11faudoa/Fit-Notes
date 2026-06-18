// ================================================================
import { Injectable, NotFoundException, ForbiddenException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository, ILike, IsNull, Or } from 'typeorm';
import { Exercise } from './exercise.entity';
import { CreateExerciseDto } from './dto/create-exercise.dto';
import { ExerciseQueryDto } from './dto/exercise-query.dto';

@Injectable()
export class ExercisesService {
  constructor(
    @InjectRepository(Exercise) private readonly repo: Repository<Exercise>,
  ) {}

  async findAll(userId: string, query: ExerciseQueryDto) {
    const qb = this.repo
      .createQueryBuilder('e')
      .where('(e.user_id IS NULL OR e.user_id = :userId)', { userId })
      .andWhere('e.is_archived = false')
      .orderBy('e.is_custom', 'ASC')
      .addOrderBy('e.name', 'ASC');

    if (query.search) {
      qb.andWhere('e.name ILIKE :search', { search: `%${query.search}%` });
    }
    if (query.category) {
      qb.andWhere('e.category = :category', { category: query.category });
    }
    if (query.muscle) {
      qb.andWhere('(e.primary_muscle = :muscle OR :muscle = ANY(e.secondary_muscles))', {
        muscle: query.muscle,
      });
    }
    if (query.equipment) {
      qb.andWhere('e.equipment = :equipment', { equipment: query.equipment });
    }
    if (query.exerciseType) {
      qb.andWhere('e.exercise_type = :exerciseType', { exerciseType: query.exerciseType });
    }
    if (query.isCustom !== undefined) {
      qb.andWhere('e.is_custom = :isCustom', { isCustom: query.isCustom });
    }

    const limit = Math.min(query.limit ?? 50, 200);
    const offset = query.offset ?? 0;
    qb.limit(limit).offset(offset);

    const [exercises, total] = await qb.getManyAndCount();
    return { exercises, total, limit, offset };
  }

  async findOne(id: string, userId: string): Promise<Exercise> {
    const exercise = await this.repo.findOne({
      where: [{ id, userId: IsNull() }, { id, userId }],
    });
    if (!exercise) throw new NotFoundException('Exercise not found');
    return exercise;
  }

  async create(dto: CreateExerciseDto, userId: string): Promise<Exercise> {
    const exercise = this.repo.create({
      ...dto,
      userId,
      isCustom: true,
    });
    return this.repo.save(exercise);
  }

  async update(id: string, dto: Partial<CreateExerciseDto>, userId: string): Promise<Exercise> {
    const exercise = await this.repo.findOne({ where: { id, userId } });
    if (!exercise) throw new NotFoundException('Exercise not found or not yours');
    Object.assign(exercise, dto);
    return this.repo.save(exercise);
  }

  async archive(id: string, userId: string): Promise<void> {
    const exercise = await this.repo.findOne({ where: { id, userId } });
    if (!exercise) throw new NotFoundException();
    exercise.isArchived = true;
    await this.repo.save(exercise);
  }

  async getCategories(): Promise<string[]> {
    const result = await this.repo
      .createQueryBuilder('e')
      .select('DISTINCT e.category', 'category')
      .where('e.is_archived = false')
      .orderBy('e.category', 'ASC')
      .getRawMany();
    return result.map(r => r.category);
  }

  async getMuscles(): Promise<string[]> {
    const result = await this.repo
      .createQueryBuilder('e')
      .select('DISTINCT e.primary_muscle', 'muscle')
      .where('e.is_archived = false')
      .orderBy('e.primary_muscle', 'ASC')
      .getRawMany();
    return result.map(r => r.muscle);
  }
}

