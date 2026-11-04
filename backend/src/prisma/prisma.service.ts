import { Injectable, OnModuleInit, OnModuleDestroy, Logger } from '@nestjs/common';
import { PrismaClient } from '@prisma/client';
import { PrismaPg } from '@prisma/adapter-pg';

@Injectable()
export class PrismaService extends PrismaClient implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(PrismaService.name);

  constructor() {
    // Local Flutter builds can briefly saturate the CPU while several requests
    // wait for the same owner lock. Keep the wait bounded without a 2 s race.
    super({
      adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }),
      transactionOptions: { maxWait: 10000, timeout: 15000 },
    });
  }

  async onModuleInit() {
    try {
      await this.$connect();
      this.logger.log('Connected to PostgreSQL successfully via Prisma');
    } catch (error) {
      this.logger.error('Failed to connect to PostgreSQL. Check DATABASE_URL.');
      throw error;
    }
  }

  async onModuleDestroy() {
    await this.$disconnect();
    this.logger.log('Disconnected from database');
  }
}
