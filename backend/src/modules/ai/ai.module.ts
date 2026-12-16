import { Module } from '@nestjs/common';
import { FinanceModule } from '../finance/finance.module';
import { AiProxyController, AiProxyService } from './ai-proxy';
import { AiSafetyService } from './ai-safety.service';

@Module({
  imports: [FinanceModule],
  controllers: [AiProxyController],
  providers: [AiProxyService, AiSafetyService],
  exports: [AiProxyService, AiSafetyService],
})
export class AiModule {}
