// src/main.ts
import { NestFactory } from '@nestjs/core';
import { ValidationPipe } from '@nestjs/common';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import helmet from 'helmet';
import compression from 'compression';
import { AppModule } from './app.module';

async function bootstrap() {
  const app = await NestFactory.create(AppModule, {
    logger: process.env.NODE_ENV === 'production'
      ? ['warn', 'error']
      : ['log', 'debug', 'error', 'warn'],
  });

  const PORT = parseInt(process.env.PORT ?? '3000', 10);
  const isProd = process.env.NODE_ENV === 'production';

  // ── Security headers (helmet) ──────────────────────────────
  app.use(helmet({
    contentSecurityPolicy: isProd ? undefined : false,
    crossOriginEmbedderPolicy: false,
  }));

  // ── GZIP compression ───────────────────────────────────────
  app.use(compression());

  // ── CORS ───────────────────────────────────────────────────
  const corsOrigins = (process.env.CORS_ORIGINS ?? 'http://localhost:3001').split(',');
  app.enableCors({
    origin: isProd ? corsOrigins : true,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization', 'X-Device-ID'],
    credentials: true,
  });

  // ── Global validation ──────────────────────────────────────
  app.useGlobalPipes(new ValidationPipe({
    whitelist: true,        // Strip unknown properties
    forbidNonWhitelisted: true,
    transform: true,        // Auto-transform to DTO types
    transformOptions: { enableImplicitConversion: true },
  }));

  // ── Global prefix ──────────────────────────────────────────
  app.setGlobalPrefix('v1');

  // ── Swagger (dev/staging only) ────────────────────────────
  if (!isProd) {
    const config = new DocumentBuilder()
      .setTitle('FitForge API')
      .setDescription('Gym workout tracker REST API')
      .setVersion('1.0')
      .addBearerAuth()
      .addTag('auth', 'Authentication')
      .addTag('workouts', 'Workout management')
      .addTag('exercises', 'Exercise library')
      .addTag('analytics', 'Progress analytics')
      .addTag('subscriptions', 'Premium subscriptions')
      .addTag('sync', 'Cloud sync')
      .addTag('health', 'Health checks')
      .build();

    const document = SwaggerModule.createDocument(app, config);
    SwaggerModule.setup('api', app, document, {
      swaggerOptions: { persistAuthorization: true },
    });

    console.log(`📖 Swagger UI: http://localhost:${PORT}/api`);
  }

  // ── Graceful shutdown (critical for ECS Fargate) ───────────
  // ECS sends SIGTERM before killing — we have ~30s to drain
  app.enableShutdownHooks();

  process.on('SIGTERM', async () => {
    console.log('SIGTERM received — starting graceful shutdown');
    await app.close();
    console.log('Graceful shutdown complete');
    process.exit(0);
  });

  process.on('SIGINT', async () => {
    await app.close();
    process.exit(0);
  });

  await app.listen(PORT, '0.0.0.0');
  console.log(`🏋️  FitForge API running on port ${PORT} [${process.env.NODE_ENV}]`);
}

bootstrap().catch((err) => {
  console.error('Failed to start application:', err);
  process.exit(1);
});
