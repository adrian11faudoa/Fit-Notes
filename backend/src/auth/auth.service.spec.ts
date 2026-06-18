import { Test, TestingModule } from '@nestjs/testing';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import { getRepositoryToken } from '@nestjs/typeorm';
import { ConflictException, UnauthorizedException } from '@nestjs/common';
import { AuthService } from './auth.service';
import { User } from '../users/entities/user.entity';
import { RefreshToken } from './entities/refresh-token.entity';
import * as bcrypt from 'bcryptjs';

const mockUserRepo = {
  findOne: jest.fn(),
  create: jest.fn(),
  save: jest.fn(),
  update: jest.fn(),
};

const mockTokenRepo = {
  findOne: jest.fn(),
  create: jest.fn(),
  save: jest.fn(),
  delete: jest.fn(),
  upsert: jest.fn(),
};

describe('AuthService', () => {
  let service: AuthService;

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        AuthService,
        {
          provide: getRepositoryToken(User),
          useValue: mockUserRepo,
        },
        {
          provide: getRepositoryToken(RefreshToken),
          useValue: mockTokenRepo,
        },
        {
          provide: JwtService,
          useValue: { sign: jest.fn().mockReturnValue('mock_access_token') },
        },
        {
          provide: ConfigService,
          useValue: {
            getOrThrow: jest.fn((key: string) => {
              const config = {
                GOOGLE_CLIENT_ID: 'test_google_id',
                APPLE_CLIENT_ID: 'test_apple_id',
                JWT_SECRET: 'test_secret',
              };
              return config[key] ?? 'test_value';
            }),
            get: jest.fn().mockReturnValue('15m'),
          },
        },
      ],
    }).compile();

    service = module.get<AuthService>(AuthService);
    jest.clearAllMocks();
  });

  it('should be defined', () => {
    expect(service).toBeDefined();
  });

  describe('register', () => {
    it('creates a new user and returns tokens', async () => {
      mockUserRepo.findOne.mockResolvedValue(null);
      mockUserRepo.create.mockReturnValue({
        id: 'user123',
        email: 'test@example.com',
        displayName: 'Test User',
        isPremium: false,
        subscriptionTier: 'free',
      });
      mockUserRepo.save.mockResolvedValue({
        id: 'user123',
        email: 'test@example.com',
        displayName: 'Test User',
        isPremium: false,
        subscriptionTier: 'free',
        avatarUrl: null,
      });
      mockTokenRepo.upsert.mockResolvedValue({});

      const result = await service.register({
        email: 'test@example.com',
        password: 'SecurePass123!',
        displayName: 'Test User',
        deviceId: 'device1',
      });

      expect(result.accessToken).toBe('mock_access_token');
      expect(result.user.email).toBe('test@example.com');
      expect(mockUserRepo.save).toHaveBeenCalledTimes(1);
    });

    it('throws ConflictException if email exists', async () => {
      mockUserRepo.findOne.mockResolvedValue({ id: 'existing' });

      await expect(
        service.register({
          email: 'existing@example.com',
          password: 'pass',
          displayName: 'Test',
        }),
      ).rejects.toThrow(ConflictException);
    });
  });

  describe('login', () => {
    it('returns tokens for valid credentials', async () => {
      const passwordHash = await bcrypt.hash('correctpass', 12);
      mockUserRepo.findOne.mockResolvedValue({
        id: 'user123',
        email: 'test@example.com',
        displayName: 'Test User',
        passwordHash,
        isPremium: false,
        subscriptionTier: 'free',
        avatarUrl: null,
      });
      mockTokenRepo.upsert.mockResolvedValue({});

      const result = await service.login({
        email: 'test@example.com',
        password: 'correctpass',
        deviceId: 'device1',
      });

      expect(result.accessToken).toBeDefined();
      expect(result.refreshToken).toBeDefined();
    });

    it('throws UnauthorizedException for wrong password', async () => {
      const passwordHash = await bcrypt.hash('correctpass', 12);
      mockUserRepo.findOne.mockResolvedValue({
        id: 'user123',
        email: 'test@example.com',
        passwordHash,
      });

      await expect(
        service.login({
          email: 'test@example.com',
          password: 'wrongpass',
        }),
      ).rejects.toThrow(UnauthorizedException);
    });

    it('throws UnauthorizedException for unknown email', async () => {
      mockUserRepo.findOne.mockResolvedValue(null);

      await expect(
        service.login({ email: 'noone@example.com', password: 'pass' }),
      ).rejects.toThrow(UnauthorizedException);
    });
  });
});

