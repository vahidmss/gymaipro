import { AiProxyController, AiProxyService } from './ai-proxy';
import { Module } from '@nestjs/common';
import { AiController } from './ai.controller';
import { AiService } from './ai.service';

@Module({
  controllers: [AiController, AiProxyController],
  providers: [AiService, AiProxyService],
  exports: [AiService],
})
export class AiModule {}
