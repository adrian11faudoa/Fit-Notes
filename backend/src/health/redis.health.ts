// ================================================================
import { Injectable } from '@nestjs/common';
import { HealthIndicator, HealthIndicatorResult, HealthCheckError } from '@nestjs/terminus';
import { ConfigService } from '@nestjs/config';
import Redis from 'ioredis';

@Injectable()
export class RedisHealthIndicator extends HealthIndicator {
  private client: Redis;

  constructor(config: ConfigService) {
    super();
    this.client = new Redis({
      host: config.get('REDIS_HOST', 'localhost'),
      port: config.get<number>('REDIS_PORT', 6379),
      password: config.get('REDIS_PASS') || undefined,
      tls: config.get('REDIS_TLS') === 'true' ? {} : undefined,
      lazyConnect: true,
      maxRetriesPerRequest: 1,
    });
  }

  async isHealthy(key: string): Promise<HealthIndicatorResult> {
    try {
      const pong = await this.client.ping();
      const isHealthy = pong === 'PONG';
      const result = this.getStatus(key, isHealthy, { message: pong });
      if (isHealthy) return result;
      throw new HealthCheckError('Redis check failed', result);
    } catch (err) {
      const result = this.getStatus(key, false, { message: err.message });
      throw new HealthCheckError('Redis check failed', result);
    }
  }
}
