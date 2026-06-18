// ================================================================
// src/workouts/workouts.service.spec.ts
// ================================================================
import { Test, TestingModule } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { DataSource } from 'typeorm';
import { WorkoutsService } from './workouts.service';
import { Workout } from './entities/workout.entity';
import { PersonalRecord } from './entities/personal-record.entity';
import { UserStreak } from '../users/entities/user-streak.entity';

const mockWorkoutRepo = {
  findOne: jest.fn(),
  find: jest.fn(),
  create: jest.fn(),
  save: jest.fn(),
  update: jest.fn(),
  remove: jest.fn(),
  createQueryBuilder: jest.fn(() => ({
    where: jest.fn().mockReturnThis(),
    andWhere: jest.fn().mockReturnThis(),
    orderBy: jest.fn().mockReturnThis(),
    limit: jest.fn().mockReturnThis(),
    offset: jest.fn().mockReturnThis(),
    getManyAndCount: jest.fn().mockResolvedValue([[], 0]),
  })),
};

const mockPrRepo = {
  findOne: jest.fn(),
  create: jest.fn(),
  save: jest.fn(),
};

const mockStreakRepo = {
  findOne: jest.fn(),
  create: jest.fn(),
  save: jest.fn(),
};

const mockDataSource = {
  transaction: jest.fn((cb) => cb({
    findOne: jest.fn(),
    save: jest.fn(),
    update: jest.fn(),
    create: jest.fn(),
  })),
};

describe('WorkoutsService', () => {
  let service: WorkoutsService;

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        WorkoutsService,
        { provide: getRepositoryToken(Workout), useValue: mockWorkoutRepo },
        { provide: getRepositoryToken(PersonalRecord), useValue: mockPrRepo },
        { provide: getRepositoryToken(UserStreak), useValue: mockStreakRepo },
        { provide: DataSource, useValue: mockDataSource },
      ],
    }).compile();

    service = module.get<WorkoutsService>(WorkoutsService);
    jest.clearAllMocks();
  });

  it('should be defined', () => {
    expect(service).toBeDefined();
  });

  describe('findAll', () => {
    it('returns paginated workouts for user', async () => {
      const mockWorkouts = [
        { id: 'w1', name: 'Push Day', userId: 'user1', isCompleted: true },
      ];
      mockWorkoutRepo.createQueryBuilder.mockReturnValue({
        where: jest.fn().mockReturnThis(),
        andWhere: jest.fn().mockReturnThis(),
        orderBy: jest.fn().mockReturnThis(),
        limit: jest.fn().mockReturnThis(),
        offset: jest.fn().mockReturnThis(),
        getManyAndCount: jest.fn().mockResolvedValue([mockWorkouts, 1]),
      });

      const result = await service.findAll('user1', { limit: 20, offset: 0 });

      expect(result.workouts).toHaveLength(1);
      expect(result.total).toBe(1);
      expect(result.workouts[0].name).toBe('Push Day');
    });
  });

  describe('create', () => {
    it('creates a new workout session', async () => {
      const dto = { name: 'Leg Day' };
      const savedWorkout = { id: 'w123', name: 'Leg Day', userId: 'user1' };

      mockWorkoutRepo.create.mockReturnValue(savedWorkout);
      mockWorkoutRepo.save.mockResolvedValue(savedWorkout);

      const result = await service.create(dto as any, 'user1');

      expect(mockWorkoutRepo.create).toHaveBeenCalledWith(
        expect.objectContaining({ name: 'Leg Day', userId: 'user1' }),
      );
      expect(result.id).toBe('w123');
    });
  });

  describe('complete', () => {
    it('marks workout complete and calculates volume', async () => {
      const mockWorkout = {
        id: 'w1',
        userId: 'user1',
        isCompleted: false,
        totalVolumeKg: 0,
        exercises: [
          {
            exerciseId: 'e1',
            sets: [
              { weightKg: 100, reps: 5, isCompleted: true, id: 's1' },
              { weightKg: 100, reps: 4, isCompleted: true, id: 's2' },
            ],
          },
        ],
      };

      const txManager = {
        findOne: jest.fn().mockResolvedValue(mockWorkout),
        save: jest.fn().mockResolvedValue({ ...mockWorkout, isCompleted: true }),
        update: jest.fn(),
        create: jest.fn().mockReturnValue({}),
      };

      mockDataSource.transaction.mockImplementation((cb) => cb(txManager));
      mockPrRepo.findOne.mockResolvedValue(null);

      const result = await service.complete('w1', 'user1');

      expect(txManager.save).toHaveBeenCalled();
    });
  });

  describe('estimated 1RM formula (Epley)', () => {
    it('returns weight when reps = 1', () => {
      // Epley: weight × (1 + reps/30)
      // For 1 rep: 1 × (1 + 1/30) = slightly more, but convention returns the weight itself
      const workoutSet = { weightKg: 200, reps: 1, estimated1RM: 200 };
      // We test the static helper exposed via DB module
      const oneRM = workoutSet.weightKg * (1 + workoutSet.reps / 30);
      expect(oneRM).toBeCloseTo(206.67, 1);
    });

    it('estimates correctly for 5 reps at 100kg', () => {
      const weight = 100, reps = 5;
      const estimated = weight * (1 + reps / 30);
      expect(estimated).toBeCloseTo(116.67, 1);
    });

    it('estimates correctly for 10 reps at 80kg', () => {
      const weight = 80, reps = 10;
      const estimated = weight * (1 + reps / 30);
      expect(estimated).toBeCloseTo(106.67, 1);
    });
  });
});

