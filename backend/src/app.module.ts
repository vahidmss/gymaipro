import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { AdminModule } from './modules/admin/admin.module';
import { AiModule } from './modules/ai/ai.module';
import { AuthModule } from './modules/auth/auth.module';
import { ChatModule } from './modules/chat/chat.module';
import { GamificationModule } from './modules/gamification/gamification.module';
import { NotificationsModule } from './modules/notifications/notifications.module';
import { NutritionModule } from './modules/nutrition/nutrition.module';
import { PaymentsModule } from './modules/payments/payments.module';
import { SmsModule } from './modules/sms/sms.module';
import { StorageModule } from './modules/storage/storage.module';
import { TrainersModule } from './modules/trainers/trainers.module';
import { UsersModule } from './modules/users/users.module';
import { WalletModule } from './modules/wallet/wallet.module';
import { WorkoutsModule } from './modules/workouts/workouts.module';
import { PrismaModule } from './prisma/prisma.module';
import { ClientModule } from './modules/client/client.module';
import { HealthController } from './health.controller';
import { RealtimeModule } from './common/realtime.module';
import { SocialModule } from './modules/social/social.module';
import { FinanceModule } from './modules/finance/finance.module';

@Module({
  controllers: [HealthController],
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    PrismaModule,
    RealtimeModule,
    SocialModule,
    FinanceModule,
    ClientModule,
    SmsModule,
    StorageModule,
    AuthModule,
    UsersModule,
    WorkoutsModule,
    NutritionModule,
    TrainersModule,
    ChatModule,
    WalletModule,
    PaymentsModule,
    GamificationModule,
    AiModule,
    NotificationsModule,
    AdminModule,
  ],
})
export class AppModule {}
