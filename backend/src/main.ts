import { Logger, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import { NestExpressApplication } from '@nestjs/platform-express';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import * as fs from 'fs';
import * as path from 'path';
import { AppModule } from './app.module';
import { AllExceptionsFilter } from './common/filters/all-exceptions.filter';
import { LoggingInterceptor } from './common/interceptors/logging.interceptor';

async function bootstrap() {
  const logger = new Logger('Bootstrap');
  const app = await NestFactory.create<NestExpressApplication>(AppModule);

  const configService = app.get(ConfigService);
  const port = configService.get<number>('PORT', 3000);
  const apiPrefix = configService.get<string>('API_PREFIX', 'api');
  const host = configService.get<string>('HOST', '127.0.0.1');
  const allowedOrigins = configService.get<string>('CORS_ORIGINS', '').split(',').map((v) => v.trim()).filter(Boolean);

  // Robust CORS supporting both mobile apps, web browsers, and credentials
  app.enableCors({
    origin: (origin, callback) => {
      const localDevelopment = configService.get('NODE_ENV') !== 'production' &&
        /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin || '');
      callback(null, !origin || localDevelopment || allowedOrigins.includes(origin));
    },
    methods: 'GET,HEAD,PUT,PATCH,POST,DELETE,OPTIONS',
    credentials: true,
    allowedHeaders: 'Content-Type,Accept,Authorization,X-Requested-With',
  });

  // Global Prefix
  app.setGlobalPrefix(apiPrefix);

  // Global Exception Filter
  app.useGlobalFilters(new AllExceptionsFilter());

  // Global Logging Interceptor
  app.useGlobalInterceptors(new LoggingInterceptor());

  // Global DTO Validation Pipe
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      transform: true,
      forbidNonWhitelisted: false,
    }),
  );

  // Ensure uploads directory exists and serve static files
  const uploadDir = path.resolve(process.cwd(), 'uploads');
  if (!fs.existsSync(uploadDir)) {
    fs.mkdirSync(uploadDir, { recursive: true });
  }
  app.useStaticAssets(uploadDir, {
    prefix: '/uploads/',
  });

  // OpenAPI Swagger Documentation
  const config = new DocumentBuilder()
    .setTitle('GymAI Pro API')
    .setDescription('مستندات و درگاه تعاملی API های سرور GymAI Pro (NestJS + Prisma + PostgreSQL)')
    .setVersion('2.0.0')
    .addBearerAuth()
    .build();

  const document = SwaggerModule.createDocument(app, config);
  SwaggerModule.setup(`${apiPrefix}/docs`, app, document, {
    customSiteTitle: 'GymAI Pro API Documentation',
  });

  await app.listen(port, host);
  logger.log(`🚀 GymAI Pro Backend is running on: http://localhost:${port}/${apiPrefix}`);
  logger.log(`📚 Swagger Interactive API Docs: http://localhost:${port}/${apiPrefix}/docs`);
}

bootstrap().catch(() => {
  Logger.error('Backend startup failed. Check PostgreSQL and backend/.env.', 'Bootstrap');
  process.exitCode = 1;
});
