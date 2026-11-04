import { AiProxyController, AiProxyService } from './ai-proxy';
import { Module } from '@nestjs/common';
import { AiController } from './ai.controller';
import { AiService } from './ai.service';
import { FinanceModule } from '../finance/finance.module';

@Module({
  imports: [FinanceModule],
  controllers: [AiController, AiProxyController],
  providers: [AiService, AiProxyService],
  exports: [AiService],
})
export class AiModule {}
