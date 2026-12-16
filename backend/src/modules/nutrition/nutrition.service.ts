import { foodScale } from '../../common/food-stats';
import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { assertCanAssignProgram } from '../../common/program-access';
import { identitySelect } from '../../common/social-access';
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
    await assertCanAssignProgram(this.prisma, creatorId, athleteId);
    const isTrainer = creatorId !== athleteId;

    return this.prisma.$transaction(async tx => {
      // Deactivate previous active plans
      await tx.mealPlan.updateMany({
        where: { athleteId, isActive: true },
        data: { isActive: false },
      });

      return tx.mealPlan.create({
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
    });
  }

  /**
   * Get current active meal plan for athlete.
   */
  async getActiveMealPlan(athleteId: string) {
    return this.prisma.mealPlan.findFirst({
      where: { athleteId, isActive: true },
      include: {
        trainer: { select: identitySelect },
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
    const label = dateStr ? dateStr.slice(0, 10) : new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Tehran' }).format(new Date());
    const targetDate = new Date(label);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(label) || !Number.isFinite(targetDate.getTime()) || targetDate.toISOString().slice(0, 10) !== label) throw new BadRequestException('Invalid date');
    const startOfDay = targetDate, endOfDay = new Date(targetDate.getTime() + 86400000 - 1);

    const logs = await this.prisma.mealLog.findMany({
      where: {
        userId,
        date: { gte: startOfDay, lte: endOfDay },
      },
      include: { food: true },
      orderBy: { date: 'asc' },
    });

    const day = new Date(targetDate.toISOString().slice(0, 10));
    const editor = await this.prisma.foodDailyLog.findUnique({ where: { userId_logDate: { userId, logDate: day } } });
    let totalCalories = 0, totalProtein = 0, totalCarbs = 0, totalFat = 0;
    if (editor) {
      const meals = Array.isArray(editor.meals) ? editor.meals as any[] : [];
      const entries = meals.flatMap(meal => Array.isArray(meal.foods) ? meal.foods : []);
      const foods = await this.prisma.food.findMany({ where: { id: { in: entries.map(f => Number(f.food_id)).filter(Number.isInteger) } } });
      for (const entry of entries) {
        const food = foods.find(f => f.id === Number(entry.food_id));
        if (!food || !Number.isFinite(entry.amount) || entry.amount <= 0) continue;
        const ratio = foodScale(food, entry.amount, entry.unit || food.servingUnit);
        totalCalories += food.calories * ratio; totalProtein += food.protein * ratio;
        totalCarbs += food.carbs * ratio; totalFat += food.fat * ratio;
      }
    } else for (const log of logs) {
      totalCalories += log.calories || 0; totalProtein += log.protein || 0;
      totalCarbs += log.carbs || 0; totalFat += log.fat || 0;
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
      source: editor ? 'daily' : 'normalized',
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
