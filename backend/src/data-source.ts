// src/data-source.ts
// Used by TypeORM CLI: npm run migration:run
import 'reflect-metadata';
import { DataSource } from 'typeorm';
import * as dotenv from 'dotenv';

dotenv.config();

export const AppDataSource = new DataSource({
  type: 'postgres',
  host: process.env.DB_HOST ?? 'localhost',
  port: parseInt(process.env.DB_PORT ?? '5432'),
  username: process.env.DB_USER ?? 'fitforge',
  password: process.env.DB_PASS ?? 'fitforge',
  database: process.env.DB_NAME ?? 'fitforge',
  ssl: process.env.NODE_ENV === 'production'
    ? { rejectUnauthorized: true }
    : false,
  entities: [__dirname + '/**/*.entity{.ts,.js}'],
  migrations: [__dirname + '/../migrations/**/*{.ts,.js}'],
  logging: process.env.NODE_ENV === 'development',
  synchronize: false,
});
