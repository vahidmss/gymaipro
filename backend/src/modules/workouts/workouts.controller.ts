import {
  Body,
  Controller,
  Get,
  Param,
  ParseIntPipe,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Public, Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { CreateWorkoutLogDto, CreateWorkoutProgramDto, CustomExerciseDto } from './dto/workouts.dto';
import { WorkoutsService } from './workouts.service';

@ApiTags('Workouts & Exercises')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('workouts')
export class WorkoutsController {
  constructor(private readonly workoutsService: WorkoutsService) {}

  @Public()
  @Get('exercises')
  @ApiOperation({ summary: 'دریافت لیست حرکات با فیلتر عضله، سطح، تجهیزات و جستجو' })
  @ApiQuery({ name: 'mainMuscle', required: false })
  @ApiQuery({ name: 'difficulty', required: false })
  @ApiQuery({ name: 'equipment', required: false })
  @ApiQuery({ name: 'search', required: false })
  @ApiQuery({ name: 'page', required: false })
  @ApiQuery({ name: 'limit', required: false })
  async getExercises(
    @Query('mainMuscle') mainMuscle?: string,
    @Query('difficulty') difficulty?: string,
    @Query('equipment') equipment?: string,
    @Query('search') search?: string,
    @Query('page') page?: number,
    @Query('limit') limit?: number,
  ) {
    return this.workoutsService.getExercises({ mainMuscle, difficulty, equipment, search, page, limit });
  }

  @Public()
  @Get('exercises/:id')
  @ApiOperation({ summary: 'دریافت جزئیات یک حرکت تمرینی' })
  async getExerciseById(@Param('id', ParseIntPipe) id: number) {
    return this.workoutsService.getExerciseById(id);
  }

  @Post('exercises/custom')
  @UseGuards(JwtAuthGuard, RolesGuard)
  @Roles(Role.ADMIN)
  @ApiOperation({ summary: 'ایجاد حرکت تمرینی سفارشی (فقط مدیر)' })
  async createCustomExercise(
    @CurrentUser('id') userId: string,
    @Body() dto: CustomExerciseDto,
  ) {
    return this.workoutsService.createCustomExercise(userId, dto);
  }

  @Post('programs')
  @ApiOperation({ summary: 'ایجاد برنامه تمرینی جدید (برای خود یا شاگرد)' })
  async createProgram(
    @CurrentUser('id') creatorId: string,
    @Body() dto: CreateWorkoutProgramDto,
  ) {
    return this.workoutsService.createWorkoutProgram(creatorId, dto);
  }

  @Get('programs/active')
  @ApiOperation({ summary: 'دریافت برنامه تمرینی فعال کاربر جاری' })
  async getActiveProgram(@CurrentUser('id') athleteId: string) {
    return this.workoutsService.getActiveProgram(athleteId);
  }

  @Post('logs')
  @ApiOperation({ summary: 'ثبت رکورد انجام تمرین روزانه' })
  async logWorkout(
    @CurrentUser('id') userId: string,
    @Body() dto: CreateWorkoutLogDto,
  ) {
    return this.workoutsService.logWorkout(userId, dto);
  }

  @Get('logs')
  @ApiOperation({ summary: 'دریافت تاریخچه لاگ‌های تمرین' })
  async getLogs(
    @CurrentUser('id') userId: string,
    @Query('startDate') startDate?: string,
    @Query('endDate') endDate?: string,
  ) {
    return this.workoutsService.getWorkoutLogs(userId, startDate, endDate);
  }

  @Get('heatmap')
  @ApiOperation({ summary: 'محاسبه نقشه حرارتی درگیری و ریکاوری عضلات (Muscle Heatmap)' })
  async getMuscleHeatmap(@CurrentUser('id') userId: string) {
    return this.workoutsService.getMuscleHeatmap(userId);
  }
}
