import { Body, Controller, Delete, Get, Param, ParseIntPipe, Post, Put, Query, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { AthleteHubService } from './athlete-hub.service';
import { CreateCustomFoodDto, UpsertWaterLogDto } from './dto/athlete-hub.dto';

@UseGuards(JwtAuthGuard)
@Controller('athlete/hub')
export class AthleteHubController {
  constructor(private readonly service: AthleteHubService) {}

  @Get('today')
  today(@CurrentUser('id') userId: string, @Query('date') date?: string) {
    return this.service.getTodaySummary(userId, date);
  }

  @Get('exercise-prs')
  exercisePrs(@CurrentUser('id') userId: string, @Query('exerciseIds') exerciseIds?: string) {
    return this.service.getExercisePrs(userId, exerciseIds);
  }

  @Get('water')
  water(@CurrentUser('id') userId: string, @Query('date') date?: string) {
    return this.service.getWater(userId, date);
  }

  @Put('water')
  upsertWater(@CurrentUser('id') userId: string, @Body() dto: UpsertWaterLogDto) {
    return this.service.upsertWater(userId, dto);
  }

  @Get('custom-foods')
  customFoods(@CurrentUser('id') userId: string) {
    return this.service.listCustomFoods(userId);
  }

  @Post('custom-foods')
  createCustomFood(@CurrentUser('id') userId: string, @Body() dto: CreateCustomFoodDto) {
    return this.service.createCustomFood(userId, dto);
  }

  @Delete('custom-foods/:id')
  deleteCustomFood(@CurrentUser('id') userId: string, @Param('id', ParseIntPipe) id: number) {
    return this.service.deleteCustomFood(userId, id);
  }
}
