// test/app.e2e-spec.ts
import { Test, TestingModule } from '@nestjs/testing';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import * as request from 'supertest';
import { AppModule } from '../src/app.module';
import { DataSource } from 'typeorm';

describe('FitForge API (e2e)', () => {
  let app: INestApplication;
  let dataSource: DataSource;
  let accessToken: string;
  let userId: string;
  let workoutId: string;
  let exerciseId: string;

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
    app.setGlobalPrefix('v1');
    await app.init();

    dataSource = moduleFixture.get<DataSource>(DataSource);
  });

  afterAll(async () => {
    await dataSource.query(`DELETE FROM users WHERE email = 'e2e@fitforge.test'`);
    await app.close();
  });

  // ── Health ────────────────────────────────────────────────────
  describe('GET /v1/health', () => {
    it('returns 200 with status ok', () => {
      return request(app.getHttpServer())
        .get('/v1/health')
        .expect(200)
        .expect((res) => {
          expect(res.body.status).toBeDefined();
        });
    });

    it('returns 200 for liveness probe', () => {
      return request(app.getHttpServer())
        .get('/v1/health/live')
        .expect(200)
        .expect((res) => {
          expect(res.body.status).toBe('ok');
        });
    });
  });

  // ── Auth ──────────────────────────────────────────────────────
  describe('Auth flow', () => {
    it('POST /v1/auth/register — creates user and returns tokens', async () => {
      const res = await request(app.getHttpServer())
        .post('/v1/auth/register')
        .send({
          email: 'e2e@fitforge.test',
          password: 'SecurePass123!',
          displayName: 'E2E Tester',
        })
        .expect(201);

      expect(res.body.accessToken).toBeDefined();
      expect(res.body.refreshToken).toBeDefined();
      expect(res.body.user.email).toBe('e2e@fitforge.test');
      expect(res.body.user.isPremium).toBe(false);

      accessToken = res.body.accessToken;
      userId = res.body.user.id;
    });

    it('POST /v1/auth/register — rejects duplicate email', async () => {
      await request(app.getHttpServer())
        .post('/v1/auth/register')
        .send({
          email: 'e2e@fitforge.test',
          password: 'AnotherPass123!',
          displayName: 'Duplicate',
        })
        .expect(409);
    });

    it('POST /v1/auth/login — valid credentials', async () => {
      const res = await request(app.getHttpServer())
        .post('/v1/auth/login')
        .send({
          email: 'e2e@fitforge.test',
          password: 'SecurePass123!',
        })
        .expect(200);

      expect(res.body.accessToken).toBeDefined();
    });

    it('POST /v1/auth/login — wrong password returns 401', () => {
      return request(app.getHttpServer())
        .post('/v1/auth/login')
        .send({ email: 'e2e@fitforge.test', password: 'wrongpass' })
        .expect(401);
    });

    it('GET /v1/users/me — returns authenticated user', () => {
      return request(app.getHttpServer())
        .get('/v1/users/me')
        .set('Authorization', `Bearer ${accessToken}`)
        .expect(200)
        .expect((res) => {
          expect(res.body.email).toBe('e2e@fitforge.test');
          expect(res.body.passwordHash).toBeUndefined(); // Should not expose hash
        });
    });

    it('GET /v1/users/me — returns 401 without token', () => {
      return request(app.getHttpServer())
        .get('/v1/users/me')
        .expect(401);
    });
  });

  // ── Exercises ─────────────────────────────────────────────────
  describe('Exercises', () => {
    it('GET /v1/exercises — returns built-in library', async () => {
      const res = await request(app.getHttpServer())
        .get('/v1/exercises')
        .set('Authorization', `Bearer ${accessToken}`)
        .expect(200);

      expect(res.body.exercises).toBeInstanceOf(Array);
      expect(res.body.total).toBeGreaterThan(0);
      exerciseId = res.body.exercises[0].id;
    });

    it('GET /v1/exercises — filters by category', async () => {
      const res = await request(app.getHttpServer())
        .get('/v1/exercises?category=Chest')
        .set('Authorization', `Bearer ${accessToken}`)
        .expect(200);

      expect(res.body.exercises.every((e: any) => e.category === 'Chest')).toBe(true);
    });

    it('POST /v1/exercises — creates custom exercise', async () => {
      const res = await request(app.getHttpServer())
        .post('/v1/exercises')
        .set('Authorization', `Bearer ${accessToken}`)
        .send({
          name: 'E2E Custom Exercise',
          category: 'Arms',
          primaryMuscle: 'Biceps',
          equipment: 'Dumbbell',
          exerciseType: 'weight_reps',
        })
        .expect(201);

      expect(res.body.isCustom).toBe(true);
      expect(res.body.userId).toBe(userId);
    });
  });

  // ── Workouts ──────────────────────────────────────────────────
  describe('Workout lifecycle', () => {
    it('POST /v1/workouts — creates a workout session', async () => {
      const res = await request(app.getHttpServer())
        .post('/v1/workouts')
        .set('Authorization', `Bearer ${accessToken}`)
        .send({
          name: 'E2E Push Day',
          startedAt: new Date().toISOString(),
        })
        .expect(201);

      expect(res.body.name).toBe('E2E Push Day');
      expect(res.body.isCompleted).toBe(false);
      workoutId = res.body.id;
    });

    it('GET /v1/workouts — lists user workouts', async () => {
      const res = await request(app.getHttpServer())
        .get('/v1/workouts')
        .set('Authorization', `Bearer ${accessToken}`)
        .expect(200);

      expect(res.body.workouts.length).toBeGreaterThan(0);
    });

    it('PATCH /v1/workouts/:id — updates workout name', async () => {
      await request(app.getHttpServer())
        .patch(`/v1/workouts/${workoutId}`)
        .set('Authorization', `Bearer ${accessToken}`)
        .send({ name: 'E2E Push Day (Updated)' })
        .expect(200)
        .expect((res) => {
          expect(res.body.name).toBe('E2E Push Day (Updated)');
        });
    });

    it('POST /v1/workouts/:id/complete — completes workout, detects PRs', async () => {
      const res = await request(app.getHttpServer())
        .post(`/v1/workouts/${workoutId}/complete`)
        .set('Authorization', `Bearer ${accessToken}`)
        .expect(200);

      expect(res.body.workout.isCompleted).toBe(true);
      expect(res.body.newPRs).toBeInstanceOf(Array);
    });
  });

  // ── Analytics ─────────────────────────────────────────────────
  describe('Analytics', () => {
    it('GET /v1/analytics/summary — returns summary', async () => {
      const res = await request(app.getHttpServer())
        .get('/v1/analytics/summary')
        .set('Authorization', `Bearer ${accessToken}`)
        .expect(200);

      expect(res.body).toMatchObject({
        totalWorkouts: expect.any(Number),
        totalVolumeKg: expect.any(Number),
        currentStreak: expect.any(Number),
        weeklyWorkouts: expect.any(Number),
      });
    });

    it('GET /v1/analytics/muscles — returns distribution', async () => {
      const res = await request(app.getHttpServer())
        .get('/v1/analytics/muscles')
        .set('Authorization', `Bearer ${accessToken}`)
        .expect(200);

      expect(res.body.distribution).toBeInstanceOf(Array);
    });

    it('GET /v1/analytics/insights — requires premium (403)', () => {
      return request(app.getHttpServer())
        .get('/v1/analytics/insights')
        .set('Authorization', `Bearer ${accessToken}`)
        .expect(403); // Free user blocked by PremiumGuard
    });
  });

  // ── Sync ──────────────────────────────────────────────────────
  describe('Cloud Sync', () => {
    it('POST /v1/sync/push — accepts changes array', async () => {
      const res = await request(app.getHttpServer())
        .post('/v1/sync/push')
        .set('Authorization', `Bearer ${accessToken}`)
        .set('X-Device-ID', 'test-device')
        .send({
          changes: [],
          lastSyncAt: new Date(Date.now() - 3600000).toISOString(),
        })
        .expect(200);

      expect(res.body.accepted).toBe(0);
      expect(res.body.rejected).toBe(0);
    });

    it('GET /v1/sync/pull — returns server changes', async () => {
      const res = await request(app.getHttpServer())
        .get('/v1/sync/pull')
        .query({ since: new Date(Date.now() - 3600000).toISOString() })
        .set('Authorization', `Bearer ${accessToken}`)
        .expect(200);

      expect(res.body.changes).toBeInstanceOf(Array);
      expect(res.body.serverTime).toBeDefined();
    });
  });

  // ── Rate limiting ─────────────────────────────────────────────
  describe('Rate limiting', () => {
    it('blocks excessive login attempts', async () => {
      const attempts = Array.from({ length: 12 }, () =>
        request(app.getHttpServer())
          .post('/v1/auth/login')
          .send({ email: 'ratelimit@test.com', password: 'wrong' })
      );
      const results = await Promise.all(attempts);
      const blocked = results.some((r) => r.status === 429);
      expect(blocked).toBe(true);
    });
  });
});
