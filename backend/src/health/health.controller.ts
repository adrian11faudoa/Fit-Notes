// src/health/health.controller.ts
import { Controller, Get } from '@nestjs/common';
import { ApiTags, ApiOperation } from '@nestjs/swagger';
import {
  HealthCheck,
  HealthCheckService,
  TypeOrmHealthIndicator,
  MemoryHealthIndicator,
  DiskHealthIndicator,
} from '@nestjs/terminus';
import { RedisHealthIndicator } from './redis.health';

@ApiTags('health')
@Controller('health')
export class HealthController {
  constructor(
    private readonly health: HealthCheckService,
    private readonly db: TypeOrmHealthIndicator,
    private readonly memory: MemoryHealthIndicator,
    private readonly disk: DiskHealthIndicator,
    private readonly redis: RedisHealthIndicator,
  ) {}

  @Get()
  @HealthCheck()
  @ApiOperation({ summary: 'Health check — used by ALB and ECS' })
  check() {
    return this.health.check([
      // Database
      () => this.db.pingCheck('database', { timeout: 3000 }),

      // Redis
      () => this.redis.isHealthy('redis'),

      // Memory — alert if heap > 400MB
      () => this.memory.checkHeap('memory_heap', 400 * 1024 * 1024),

      // RSS memory
      () => this.memory.checkRSS('memory_rss', 512 * 1024 * 1024),
    ]);
  }

  // Lightweight liveness probe (no DB check)
  @Get('live')
  @ApiOperation({ summary: 'Liveness probe — just confirms process is running' })
  live() {
    return { status: 'ok', timestamp: new Date().toISOString() };
  }

  // Readiness probe (checks dependencies)
  @Get('ready')
  @HealthCheck()
  @ApiOperation({ summary: 'Readiness probe — checks all dependencies' })
  ready() {
    return this.health.check([
      () => this.db.pingCheck('database', { timeout: 2000 }),
      () => this.redis.isHealthy('redis'),
    ]);
  }
}
