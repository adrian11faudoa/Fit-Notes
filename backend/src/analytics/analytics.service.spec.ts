import { Test, TestingModule } from '@nestjs/testing';
import { DataSource } from 'typeorm';
import { AnalyticsService } from './analytics.service';

describe('AnalyticsService', () => {
  let service: AnalyticsService;

  const mockDataSource = {
    query: jest.fn(),
    createQueryBuilder: jest.fn(() => ({
      select: jest.fn().mockReturnThis(),
      from: jest.fn().mockReturnThis(),
      join: jest.fn().mockReturnThis(),
      where: jest.fn().mockReturnThis(),
      andWhere: jest.fn().mockReturnThis(),
      orderBy: jest.fn().mockReturnThis(),
      getRawMany: jest.fn().mockResolvedValue([]),
    })),
  };

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        AnalyticsService,
        { provide: DataSource, useValue: mockDataSource },
      ],
    }).compile();
    service = module.get<AnalyticsService>(AnalyticsService);
    jest.clearAllMocks();
  });

  it('should be defined', () => {
    expect(service).toBeDefined();
  });

  describe('getSummary', () => {
    it('returns summary with defaults on empty data', async () => {
      mockDataSource.query
        .mockResolvedValueOnce([{ totalWorkouts: '0', totalVolumeKg: '0', avgDurationSecs: '0' }])
        .mockResolvedValueOnce([{ current_streak: 0, longest_streak: 0 }])
        .mockResolvedValueOnce([{ count: '0' }])
        .mockResolvedValueOnce([{ current_month: '0', prev_month: '0' }]);
      mockDataSource.createQueryBuilder.mockReturnValue({
        select: jest.fn().mockReturnThis(),
        from: jest.fn().mockReturnThis(),
        join: jest.fn().mockReturnThis(),
        where: jest.fn().mockReturnThis(),
        andWhere: jest.fn().mockReturnThis(),
        orderBy: jest.fn().mockReturnThis(),
        limit: jest.fn().mockReturnThis(),
        getRawMany: jest.fn().mockResolvedValue([]),
      });

      const result = await service.getSummary('user1');

      expect(result).toMatchObject({
        totalWorkouts: 0,
        totalVolumeKg: 0,
        currentStreak: 0,
        longestStreak: 0,
        weeklyWorkouts: 0,
        monthlyVolumeTrend: 0,
      });
    });
  });

  describe('getExerciseProgress', () => {
    it('calculates estimated 1RM for each session', async () => {
      mockDataSource.query.mockResolvedValue([
        { date: '2024-01-01', maxWeightKg: '100', maxReps: '5' },
        { date: '2024-02-01', maxWeightKg: '105', maxReps: '5' },
      ]);

      const result = await service.getExerciseProgress('user1', 'exercise1', 90);

      expect(result).toHaveLength(2);
      expect(result[0].estimated1RM).toBeCloseTo(116.67, 1);
      expect(result[1].estimated1RM).toBeCloseTo(122.5, 1);
      expect(result[1].maxWeightKg).toBe(105);
    });
  });
});
