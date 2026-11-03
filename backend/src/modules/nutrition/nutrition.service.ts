import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { CreateFoodDto, CreateMealPlanDto, LogMealDto } from './dto/nutrition.dto';

@Injectable()
export class NutritionService {
  constructor(private prisma: PrismaService) {}

  /**
   * List foods with category and search filtering.
   */
  async getFoods(filters: { category?: string; search?: string; page?: number; limit?: number }) {
    const page = Math.max(1, Number(filters.page) || 1);
    const limit = Math.min(100, Math.max(1, Number(filters.limit) || 50));
    const skip = (page - 1) * limit;

    const where: any = {};
    if (filters.category) {
      where.category = { contains: filters.category, mode: 'insensitive' };
    }
    if (filters.search) {
      where.name = { contains: filters.search, mode: 'insensitive' };
    }

    const [total, items] = await Promise.all([
      this.prisma.food.count({ where }),
      this.prisma.food.findMany({
        where,
        skip,
        take: limit,
        orderBy: { id: 'asc' },
      }),
    ]);

    return {
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
      items,
    };
  }

  /**
   * Get single food by ID.
   */
  async getFoodById(id: number) {
    const food = await this.prisma.food.findUnique({ where: { id } });
    if (!food) {
      throw new NotFoundException('ماده غذایی یافت نشد');
    }
    return food;
  }

  /**
   * Add custom food.
   */
  async createFood(dto: CreateFoodDto) {
    return this.prisma.food.create({
      data: dto,
    });
  }

  /**
   * Create meal plan.
   */
  async createMealPlan(creatorId: string, dto: CreateMealPlanDto) {
    const athleteId = dto.athleteId || creatorId;
    const isTrainer = creatorId !== athleteId;

    // Deactivate previous active plans
    await this.prisma.mealPlan.updateMany({
      where: { athleteId, isActive: true },
      data: { isActive: false },
    });

    return this.prisma.mealPlan.create({
      data: {
        title: dto.title,
        trainerId: isTrainer ? creatorId : null,
        athleteId,
        isActive: true,
        targetCalories: dto.targetCalories,
        targetProtein: dto.targetProtein,
        targetCarbs: dto.targetCarbs,
        targetFat: dto.targetFat,
        days: {
          create: dto.days.map((day) => ({
            dayNumber: day.dayNumber,
            items: {
              create: day.items.map((item) => ({
                mealType: item.mealType,
                foodId: item.foodId,
                amount: item.amount,
                unit: item.unit || 'گرم',
                notes: item.notes,
              })),
            },
          })),
        },
      },
      include: {
        days: {
          include: {
            items: {
              include: { food: true },
            },
          },
        },
      },
    });
  }

  /**
   * Get current active meal plan for athlete.
   */
  async getActiveMealPlan(athleteId: string) {
    return this.prisma.mealPlan.findFirst({
      where: { athleteId, isActive: true },
      include: {
        trainer: { include: { profile: true } },
        days: {
          orderBy: { dayNumber: 'asc' },
          include: {
            items: {
              include: { food: true },
            },
          },
        },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  /**
   * Log meal / food eaten.
   */
  async logMeal(userId: string, dto: LogMealDto) {
    const date = dto.date ? new Date(dto.date) : new Date();

    const log = await this.prisma.mealLog.create({
      data: {
        userId,
        date,
        mealType: dto.mealType,
        foodId: dto.foodId,
        customFoodName: dto.customFoodName,
        amount: dto.amount,
        calories: dto.calories,
        protein: dto.protein,
        carbs: dto.carbs,
        fat: dto.fat,
      },
      include: { food: true },
    });

    // Reward points
    await this.prisma.profile.update({
      where: { userId },
      data: { points: { increment: 5 } },
    });

    return log;
  }

  /**
   * Get daily nutrition summary (total calories & macros eaten today).
   */
  async getDailySummary(userId: string, dateStr?: string) {
    const targetDate = dateStr ? new Date(dateStr) : new Date();
    const startOfDay = new Date(targetDate.setHours(0, 0, 0, 0));
    const endOfDay = new Date(targetDate.setHours(23, 59, 59, 999));

    const logs = await this.prisma.mealLog.findMany({
      where: {
        userId,
        date: { gte: startOfDay, lte: endOfDay },
      },
      include: { food: true },
      orderBy: { date: 'asc' },
    });

    let totalCalories = 0;
    let totalProtein = 0;
    let totalCarbs = 0;
    let totalFat = 0;

    for (const log of logs) {
      totalCalories += log.calories || 0;
      totalProtein += log.protein || 0;
      totalCarbs += log.carbs || 0;
      totalFat += log.fat || 0;
    }

    // Get active meal plan targets if any
    const activePlan = await this.prisma.mealPlan.findFirst({
      where: { athleteId: userId, isActive: true },
      select: {
        targetCalories: true,
        targetProtein: true,
        targetCarbs: true,
        targetFat: true,
      },
    });

    return {
      date: targetDate,
      consumed: {
        calories: Math.round(totalCalories),
        protein: Math.round(totalProtein),
        carbs: Math.round(totalCarbs),
        fat: Math.round(totalFat),
      },
      targets: {
        calories: activePlan?.targetCalories || 2000,
        protein: activePlan?.targetProtein || 140,
        carbs: activePlan?.targetCarbs || 200,
        fat: activePlan?.targetFat || 60,
      },
      logs,
    };
  }
}
