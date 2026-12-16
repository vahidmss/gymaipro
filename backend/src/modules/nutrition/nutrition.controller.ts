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
import { CreateFoodDto, CreateMealPlanDto, LogMealDto } from './dto/nutrition.dto';
import { NutritionService } from './nutrition.service';

@ApiTags('Nutrition & Foods')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('nutrition')
export class NutritionController {
  constructor(private readonly nutritionService: NutritionService) {}

  @Public()
  @Get('foods')
  @ApiOperation({ summary: 'دریافت لیست غذاها با فیلتر دسته‌بندی و جستجو' })
  @ApiQuery({ name: 'category', required: false })
  @ApiQuery({ name: 'search', required: false })
  @ApiQuery({ name: 'page', required: false })
  @ApiQuery({ name: 'limit', required: false })
  async getFoods(
    @Query('category') category?: string,
    @Query('search') search?: string,
    @Query('page') page?: number,
    @Query('limit') limit?: number,
  ) {
    return this.nutritionService.getFoods({ category, search, page, limit });
  }

  @Public()
  @Get('foods/:id')
  @ApiOperation({ summary: 'دریافت مشخصات یک غذا' })
  async getFoodById(@Param('id', ParseIntPipe) id: number) {
    return this.nutritionService.getFoodById(id);
  }

  @Post('foods')
  @UseGuards(JwtAuthGuard, RolesGuard)
  @Roles(Role.ADMIN)
  @ApiOperation({ summary: 'افزودن غذای جدید به بانک غذاها (فقط مدیر)' })
  async createFood(@Body() dto: CreateFoodDto) {
    return this.nutritionService.createFood(dto);
  }

  @Post('plans')
  @ApiOperation({ summary: 'ایجاد برنامه رژیم غذایی' })
  async createMealPlan(
    @CurrentUser('id') creatorId: string,
    @Body() dto: CreateMealPlanDto,
  ) {
    return this.nutritionService.createMealPlan(creatorId, dto);
  }

  @Get('plans/active')
  @ApiOperation({ summary: 'دریافت برنامه رژیمی فعال کاربر' })
  async getActivePlan(@CurrentUser('id') athleteId: string) {
    return this.nutritionService.getActiveMealPlan(athleteId);
  }

  @Post('logs')
  @ApiOperation({ summary: 'ثبت وعده غذایی مصرف شده' })
  async logMeal(
    @CurrentUser('id') userId: string,
    @Body() dto: LogMealDto,
  ) {
    return this.nutritionService.logMeal(userId, dto);
  }

  @Get('daily-summary')
  @ApiOperation({ summary: 'دریافت گزارش کالری و درشت‌مغذی‌های مصرفی امروز' })
  @ApiQuery({ name: 'date', required: false })
  async getDailySummary(
    @CurrentUser('id') userId: string,
    @Query('date') date?: string,
  ) {
    return this.nutritionService.getDailySummary(userId, date);
  }
}
