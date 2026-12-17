import { Body, Controller, Delete, Get, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { ClientService } from './client.service';
import { DailyLogDto } from './dto/client.dto';
import { ForbiddenException } from '@nestjs/common';

@UseGuards(JwtAuthGuard)
@Controller('client')
export class ClientController {
  constructor(private readonly service: ClientService) {}

  @Post('starter-program')
  starter(@CurrentUser('id') id: string, @Body() body: Record<string, any>) {
    return this.service.installStarter(id, body);
  }

  @Post('starter-program/activate')
  activateStarter(@CurrentUser('id') id: string, @Body() body: Record<string, any>) {
    return this.service.activateStarter(id, body.program_id);
  }

  @Get('exercises')
  exercises(@Query() query: Record<string, string>) { return this.service.exercises(query); }

  @Get('foods')
  catalogFoods(@CurrentUser('id') id: string, @Query() query: Record<string, string>) { return this.service.foods(query, id); }

  @Get('profiles')
  profiles(@CurrentUser('id') id: string, @Query() query: Record<string, string>) {
    return this.service.profiles(id, query);
  }

  @Patch('profiles/:id')
  updateProfile(@CurrentUser('id') id: string, @Param('id') targetId: string, @Body() body: Record<string, unknown>) {
    return this.service.updateProfile(id, body, targetId);
  }
  @Post('profiles')
  completeProfile(@CurrentUser('id') id: string, @Body() body: Record<string, unknown>) {
    if (body.id && body.id !== id || body.auth_user_id && body.auth_user_id !== id) throw new ForbiddenException();
    return this.service.updateProfile(id, body, id);
  }

  @Get('workout-daily-logs')
  workouts(@CurrentUser('id') id: string, @Query() query: Record<string, string>) {
    return this.service.dailyLogs('workout', id, query);
  }

  @Post('workout-daily-logs')
  saveWorkout(@CurrentUser('id') id: string, @Body() dto: DailyLogDto) {
    return this.service.saveDailyLog('workout', id, dto);
  }

  @Patch('workout-daily-logs/:id')
  updateWorkout(@CurrentUser('id') id: string, @Param('id') targetId: string, @Body() dto: DailyLogDto) {
    return this.service.saveDailyLog('workout', id, dto, targetId);
  }

  @Delete('workout-daily-logs/:id')
  deleteWorkout(@CurrentUser('id') id: string, @Param('id') targetId: string) {
    return this.service.deleteDailyLog('workout', id, targetId);
  }

  @Get('food-logs')
  foods(@CurrentUser('id') id: string, @Query() query: Record<string, string>) {
    return this.service.dailyLogs('food', id, query);
  }

  @Post('food-logs')
  saveFood(@CurrentUser('id') id: string, @Body() dto: DailyLogDto) {
    return this.service.saveDailyLog('food', id, dto);
  }

  @Patch('food-logs/:id')
  updateFood(@CurrentUser('id') id: string, @Param('id') targetId: string, @Body() dto: DailyLogDto) {
    return this.service.saveDailyLog('food', id, dto, targetId);
  }

  @Delete('food-logs/:id')
  deleteFood(@CurrentUser('id') id: string, @Param('id') targetId: string) {
    return this.service.deleteDailyLog('food', id, targetId);
  }

  @Delete('food-logs')
  deleteFoodByQuery(@CurrentUser('id') id: string, @Query() query: Record<string, string>) {
    return this.service.deleteDailyLogByQuery('food', id, query);
  }

  @Get('workout-programs')
  programs(@CurrentUser('id') id: string, @Query() query: Record<string, string>) {
    return this.service.listPrograms('workout', id, query);
  }

  @Post('workout-programs')
  saveProgram(@CurrentUser('id') id: string, @Body() body: Record<string, unknown>) {
    return this.service.saveProgram('workout', id, body);
  }

  @Patch('workout-programs/:id')
  updateProgram(@CurrentUser('id') id: string, @Param('id') targetId: string, @Body() body: Record<string, unknown>) {
    return this.service.saveProgram('workout', id, body, targetId);
  }

  @Delete('workout-programs/:id')
  deleteProgram(@CurrentUser('id') id: string, @Param('id') targetId: string) {
    return this.service.deleteProgram('workout', id, targetId);
  }

  @Get('meal-plans')
  plans(@CurrentUser('id') id: string, @Query() query: Record<string, string>) {
    return this.service.listPrograms('food', id, query);
  }

  @Post('meal-plans')
  savePlan(@CurrentUser('id') id: string, @Body() body: Record<string, unknown>) {
    return this.service.saveProgram('food', id, body);
  }

  @Patch('meal-plans/:id')
  updatePlan(@CurrentUser('id') id: string, @Param('id') targetId: string, @Body() body: Record<string, unknown>) {
    return this.service.saveProgram('food', id, body, targetId);
  }

  @Delete('meal-plans/:id')
  deletePlan(@CurrentUser('id') id: string, @Param('id') targetId: string) {
    return this.service.deleteProgram('food', id, targetId);
  }
}
