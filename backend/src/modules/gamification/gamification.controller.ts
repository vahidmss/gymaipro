import { RankingService } from './ranking.service';
import { Controller, Get, Post, Patch, Body, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Public } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RateLimit } from '../../common/guards/rate-limit.guard';
import { GamificationService } from './gamification.service';

@ApiTags('Gamification & Rankings')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('gamification')
export class GamificationController {
  constructor(private readonly gamificationService: GamificationService, private readonly ranking: RankingService) {}

  @Public()
  @RateLimit(30, 60)
  @Get('leaderboard')
  @ApiOperation({ summary: 'دریافت جدول برترین کاربران بر اساس امتیاز (لیدربورد)' })
  @ApiQuery({ name: 'limit', required: false })
  async getLeaderboard(@Query('limit') limit?: number) {
    return this.ranking.list(undefined, { limit });
  }

  @Get('achievements')
  @ApiOperation({ summary: 'دریافت لیست دستاوردهای کاربر جاری و درصد پیشرفت' })
  async getMyAchievements(@CurrentUser('id') userId: string) {
    return this.ranking.achievements(userId);
  }
  @Post('login') login(@CurrentUser('id') user: string) { return this.ranking.login(user); }
  @Get('rankings') rankings(@CurrentUser('id') user: string, @Query() q: any) { return this.ranking.list(user, q); }
  @Post('rankings') refresh(@CurrentUser('id') user: string, @Body() body: any, @Query() q: any) { return this.ranking.refresh(user, body, q); }
  @Patch('rankings') update(@CurrentUser('id') user: string, @Body() body: any, @Query() q: any) { return this.ranking.refresh(user, body, q); }
  @Get('score') score(@CurrentUser('id') user: string, @Query('user_id') target?: string) { return this.ranking.score(user, target); }
  @Get('achievement-progress') progress(@CurrentUser('id') user: string, @Query() q: any) { return this.ranking.achievements(user, q); }
  @Post('achievement-progress') discover(@CurrentUser('id') user: string, @Body() body: any, @Query() q: any) { return this.ranking.achievements(user, q, body).then(rows => rows.find(a => a.achievement_id === body.achievement_id) || rows[0]); }
  @Patch('achievement-progress/:id') rediscover(@CurrentUser('id') user: string, @Body() body: any, @Query() q: any) { return this.ranking.achievements(user, q, body).then(rows => rows.find(a => a.achievement_id === body.achievement_id) || rows[0]); }
}
