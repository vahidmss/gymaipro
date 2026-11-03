import { Body, Controller, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { AiService } from './ai.service';
import { AiChatDto, GenerateAiPlanDto } from './dto/ai.dto';

@ApiTags('AI Coach & Generator')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('ai')
export class AiController {
  constructor(private readonly aiService: AiService) {}

  @Post('chat')
  @ApiOperation({ summary: 'گفتگو با مربی هوشمند GymAI' })
  async chat(
    @CurrentUser('id') userId: string,
    @Body() dto: AiChatDto,
  ) {
    return this.aiService.chatWithCoach(userId, dto.message);
  }

  @Post('generate-plan')
  @ApiOperation({ summary: 'تولید برنامه تمرینی هوشمند بر اساس اطلاعات کاربر' })
  async generatePlan(
    @CurrentUser('id') userId: string,
    @Body() dto: GenerateAiPlanDto,
  ) {
    return this.aiService.generateWorkoutPlan(userId, dto);
  }
}
