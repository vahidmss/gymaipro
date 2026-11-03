import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Public } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { GamificationService } from './gamification.service';

@ApiTags('Gamification & Rankings')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('gamification')
export class GamificationController {
  constructor(private readonly gamificationService: GamificationService) {}

  @Public()
  @Get('leaderboard')
  @ApiOperation({ summary: 'دریافت جدول برترین کاربران بر اساس امتیاز (لیدربورد)' })
  @ApiQuery({ name: 'limit', required: false })
  async getLeaderboard(@Query('limit') limit?: number) {
    return this.gamificationService.getLeaderboard(limit);
  }

  @Get('achievements')
  @ApiOperation({ summary: 'دریافت لیست دستاوردهای کاربر جاری و درصد پیشرفت' })
  async getMyAchievements(@CurrentUser('id') userId: string) {
    return this.gamificationService.getMyAchievements(userId);
  }
}
