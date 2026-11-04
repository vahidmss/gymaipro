import { RankingService } from './ranking.service';
import { Module } from '@nestjs/common';
import { GamificationController } from './gamification.controller';
import { GamificationService } from './gamification.service';

@Module({
  controllers: [GamificationController],
  providers: [GamificationService, RankingService],
  exports: [GamificationService],
})
export class GamificationModule {}
