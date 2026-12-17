import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { foodScale } from '../../common/food-stats';
import { CreateCustomFoodDto, UpsertWaterLogDto } from './dto/athlete-hub.dto';

export interface ExercisePrRecord {
  exercise_id: number;
  exercise_name?: string;
  max_weight_kg: number;
  max_reps: number;
  best_1rm_kg: number;
  best_volume_kg: number;
  best_date: string;
}

@Injectable()
export class AthleteHubService {
  constructor(private readonly prisma: PrismaService) {}

  private parseDay(raw?: string): { iso: string; date: Date } {
    const iso = (raw || new Date().toISOString()).slice(0, 10);
    const parsed = new Date(`${iso}T00:00:00.000Z`);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(iso) || Number.isNaN(parsed.getTime()) || parsed.toISOString().slice(0, 10) !== iso) {
      throw new BadRequestException('تاریخ نامعتبر است');
    }
    return { iso, date: parsed };
  }

  private toNumber(v: unknown): number {
    const n = Number(v);
    return Number.isFinite(n) ? n : 0;
  }

  private calcEpley1Rm(weight: number, reps: number): number {
    if (weight <= 0 || reps <= 0) return 0;
    if (reps === 1) return Math.round(weight * 10) / 10;
    return Math.round(weight * (1 + reps / 30) * 10) / 10;
  }

  private extractExerciseEntries(sessions: any): Array<{ exerciseId: number; name?: string; sets: any[] }> {
    const out: Array<{ exerciseId: number; name?: string; sets: any[] }> = [];
    if (!Array.isArray(sessions)) return out;
    for (const session of sessions) {
      const exercises = Array.isArray(session?.exercises) ? session.exercises : [];
      for (const ex of exercises) {
        if (!ex || typeof ex !== 'object') continue;
        if (ex.type === 'superset' && Array.isArray(ex.exercises)) {
          for (const sub of ex.exercises) {
            const id = Number(sub?.exerciseId ?? sub?.exercise_id ?? 0);
            const sets = Array.isArray(sub?.sets) ? sub.sets : [];
            if (id > 0) out.push({ exerciseId: id, name: sub?.exerciseName ?? sub?.exercise_name, sets });
          }
        } else {
          const id = Number(ex.exerciseId ?? ex.exercise_id ?? 0);
          const sets = Array.isArray(ex.sets) ? ex.sets : [];
          if (id > 0) out.push({ exerciseId: id, name: ex.exerciseName ?? ex.exercise_name, sets });
        }
      }
    }
    return out;
  }

  private summarizeWorkoutSessions(sessions: any): { setsCount: number; volumeKg: number; exercisesCount: number } {
    const entries = this.extractExerciseEntries(sessions);
    let setsCount = 0;
    let volumeKg = 0;
    let exercisesCount = 0;
    for (const entry of entries) {
      let exHasDone = false;
      for (const s of entry.sets) {
        const reps = this.toNumber(s?.reps);
        const weight = this.toNumber(s?.weight);
        const timeSec = this.toNumber(s?.timeSeconds ?? s?.time_seconds);
        const isDone = s?.isCompleted === true || s?.is_completed === true || reps > 0 || weight > 0 || timeSec > 0;
        if (!isDone) continue;
        exHasDone = true;
        setsCount += 1;
        if (weight > 0 && reps > 0) {
          volumeKg += weight * reps;
        }
      }
      if (exHasDone) exercisesCount += 1;
    }
    return {
      setsCount,
      volumeKg: Math.round(volumeKg * 10) / 10,
      exercisesCount,
    };
  }

  private computeProfileTargets(profile: any): { calories: number; protein: number; carbs: number; fat: number; waterMl: number } {
    const weight = this.toNumber(profile?.weight) || 72;
    const height = this.toNumber(profile?.height) || 175;
    let age = 27;
    if (profile?.birthDate) {
      const diff = Date.now() - new Date(profile.birthDate).getTime();
      if (diff > 0) age = Math.min(85, Math.max(14, Math.floor(diff / 31557600000)));
    }
    const isFemale = String(profile?.gender || '').toUpperCase() === 'FEMALE';
    const bmr = 10 * weight + 6.25 * height - 5 * age + (isFemale ? -161 : 5);
    const multMap: Record<string, number> = {
      sedentary: 1.2,
      lightly_active: 1.375,
      moderately_active: 1.55,
      very_active: 1.725,
      extra_active: 1.9,
    };
    const mult = multMap[String(profile?.activityLevel || 'moderately_active')] || 1.55;
    let calories = Math.round(bmr * mult);
    const goal = String(profile?.fitnessGoal || '');
    if (goal === 'weight_loss') calories = Math.max(1300, calories - 400);
    else if (goal === 'muscle_gain') calories += 300;
    const protein = Math.round(weight * 1.8);
    const fat = Math.round((calories * 0.25) / 9);
    const carbs = Math.max(50, Math.round((calories - protein * 4 - fat * 9) / 4));
    const waterMl = Math.min(4500, Math.max(1800, Math.round((weight * 35) / 250) * 250));
    return { calories, protein, carbs, fat, waterMl };
  }

  async getTodaySummary(userId: string, dateStr?: string) {
    const { iso, date } = this.parseDay(dateStr);
    const thirtyDaysAgo = new Date(date.getTime() - 29 * 86400000);
    const sevenDaysAgo = new Date(date.getTime() - 6 * 86400000);

    const [profile, workoutPrograms, mealPlans, recentWorkoutLogs, todayFoodLog, todayWater] = await Promise.all([
      this.prisma.profile.findUnique({ where: { userId } }),
      this.prisma.workoutProgram.findMany({
        where: { athleteId: userId },
        orderBy: { createdAt: 'desc' },
        take: 25,
      }),
      this.prisma.mealPlan.findMany({
        where: { athleteId: userId },
        orderBy: { createdAt: 'desc' },
        take: 25,
      }),
      this.prisma.workoutDailyLog.findMany({
        where: { userId, logDate: { gte: thirtyDaysAgo, lte: date } },
        orderBy: { logDate: 'desc' },
      }),
      this.prisma.foodDailyLog.findUnique({
        where: { userId_logDate: { userId, logDate: date } },
      }),
      this.prisma.waterDailyLog.findUnique({
        where: { userId_logDate: { userId, logDate: date } },
      }),
    ]);

    const visibleWorkouts = workoutPrograms.filter((p: any) => !(p.clientDocument as any)?.is_deleted);
    const activeProgram =
      visibleWorkouts.find((p: any) => p.id === profile?.activeWorkoutProgramId) ||
      visibleWorkouts.find((p: any) => {
        const exp = (p.clientDocument as any)?.expiry_date;
        return !exp || new Date(exp).getTime() >= Date.now();
      }) ||
      visibleWorkouts[0] ||
      null;

    const visibleMealPlans = mealPlans.filter((p: any) => !(p.clientDocument as any)?.is_deleted);
    const activeMealPlan =
      visibleMealPlans.find((p: any) => {
        const doc = (p.clientDocument as any) || {};
        const exp = doc.expiry_date || p.endDate;
        return p.isActive && (!exp || new Date(exp).getTime() >= Date.now());
      }) ||
      visibleMealPlans[0] ||
      null;

    const todayWorkoutLog = recentWorkoutLogs.find((r: any) => r.logDate.toISOString().slice(0, 10) === iso);
    const todayWorkoutStats = todayWorkoutLog
      ? this.summarizeWorkoutSessions(todayWorkoutLog.sessions)
      : { setsCount: 0, volumeKg: 0, exercisesCount: 0 };

    let weeklyWorkoutDays = 0;
    let totalWorkoutsLast30d = 0;
    for (const log of recentWorkoutLogs) {
      const s = this.summarizeWorkoutSessions(log.sessions);
      if (s.setsCount > 0) {
        totalWorkoutsLast30d += 1;
        if (log.logDate >= sevenDaysAgo) weeklyWorkoutDays += 1;
      }
    }

    // Nutrition math for today in 1 batched food query
    const meals = Array.isArray(todayFoodLog?.meals) ? (todayFoodLog!.meals as any[]) : [];
    const supplements = Array.isArray(todayFoodLog?.supplements) ? (todayFoodLog!.supplements as any[]) : [];
    const foodIds = new Set<number>();
    let loggedItemsCount = 0;
    for (const m of meals) {
      for (const item of Array.isArray(m?.foods) ? m.foods : []) {
        const fid = Number(item?.food_id ?? item?.foodId ?? 0);
        if (fid > 0) {
          foodIds.add(fid);
          loggedItemsCount += 1;
        }
      }
    }
    const foodRows = foodIds.size
      ? await this.prisma.food.findMany({ where: { id: { in: [...foodIds] } } })
      : [];
    const foodMap = new Map(foodRows.map((f: any) => [f.id, f]));

    let calories = 0;
    let protein = 0;
    let carbs = 0;
    let fat = 0;
    for (const m of meals) {
      for (const item of Array.isArray(m?.foods) ? m.foods : []) {
        const fid = Number(item?.food_id ?? item?.foodId ?? 0);
        const food = foodMap.get(fid);
        if (!food) continue;
        const amount = this.toNumber(item?.amount);
        if (amount <= 0) continue;
        const unit = String(item?.unit || 'گرم');
        const scale = foodScale(food, amount, unit);
        calories += this.toNumber(food.calories) * scale;
        protein += this.toNumber(food.protein) * scale;
        carbs += this.toNumber(food.carbs) * scale;
        fat += this.toNumber(food.fat) * scale;
      }
    }

    const fallbackTargets = this.computeProfileTargets(profile);
    const targetCalories = Math.round(this.toNumber(activeMealPlan?.targetCalories) || fallbackTargets.calories);
    const targetProtein = Math.round(this.toNumber(activeMealPlan?.targetProtein) || fallbackTargets.protein);
    const targetCarbs = Math.round(this.toNumber(activeMealPlan?.targetCarbs) || fallbackTargets.carbs);
    const targetFat = Math.round(this.toNumber(activeMealPlan?.targetFat) || fallbackTargets.fat);

    const supplementsTotal = supplements.length;
    const supplementsCompleted = supplements.filter((s: any) => s?.followedPlan === true || s?.followed_plan === true).length;

    const recentPrs = (await this.computePrMap(recentWorkoutLogs)).slice(0, 5);

    const activeDoc = (activeProgram?.clientDocument as any) || {};
    const activeExp = activeDoc.expiry_date ? String(activeDoc.expiry_date) : null;
    const sessionsArr = Array.isArray(activeDoc?.data?.sessions) ? activeDoc.data.sessions : [];

    const mealDoc = (activeMealPlan?.clientDocument as any) || {};
    const mealExp = mealDoc.expiry_date ? String(mealDoc.expiry_date) : activeMealPlan?.endDate?.toISOString() || null;

    return {
      date: iso,
      streak_days: profile?.streakDays || 0,
      points: profile?.points || 0,
      weekly_workout_days: weeklyWorkoutDays,
      total_workouts_30d: totalWorkoutsLast30d,
      active_workout_program: activeProgram
        ? {
            id: activeProgram.id,
            title: activeProgram.title,
            sessions_count: sessionsArr.length,
            expiry_date: activeExp,
            is_expired: activeExp ? new Date(activeExp).getTime() < Date.now() : false,
          }
        : null,
      workout_today: {
        has_logged: todayWorkoutStats.setsCount > 0,
        sets_count: todayWorkoutStats.setsCount,
        exercises_count: todayWorkoutStats.exercisesCount,
        volume_kg: todayWorkoutStats.volumeKg,
      },
      active_meal_plan: activeMealPlan
        ? {
            id: activeMealPlan.id,
            title: activeMealPlan.title,
            expiry_date: mealExp,
            is_expired: mealExp ? new Date(mealExp).getTime() < Date.now() : false,
          }
        : null,
      nutrition_today: {
        calories: Math.round(calories),
        protein: Math.round(protein * 10) / 10,
        carbs: Math.round(carbs * 10) / 10,
        fat: Math.round(fat * 10) / 10,
        target_calories: targetCalories,
        target_protein: targetProtein,
        target_carbs: targetCarbs,
        target_fat: targetFat,
        logged_items_count: loggedItemsCount,
        supplements_total: supplementsTotal,
        supplements_completed: supplementsCompleted,
      },
      water_today: {
        amount_ml: todayWater?.amountMl ?? 0,
        target_ml: todayWater?.targetMl ?? fallbackTargets.waterMl,
      },
      recent_prs: recentPrs,
    };
  }

  private async computePrMap(logs: any[], filterIds?: Set<number>): Promise<ExercisePrRecord[]> {
    const byExercise = new Map<number, ExercisePrRecord>();
    for (const row of logs) {
      const dateIso = row.logDate instanceof Date ? row.logDate.toISOString().slice(0, 10) : String(row.logDate).slice(0, 10);
      for (const entry of this.extractExerciseEntries(row.sessions)) {
        if (filterIds && filterIds.size > 0 && !filterIds.has(entry.exerciseId)) continue;
        for (const s of entry.sets) {
          const weight = this.toNumber(s?.weight);
          const reps = this.toNumber(s?.reps);
          if (weight <= 0 || reps <= 0) continue;
          const est1Rm = this.calcEpley1Rm(weight, reps);
          const vol = Math.round(weight * reps * 10) / 10;
          const prev = byExercise.get(entry.exerciseId);
          if (!prev) {
            byExercise.set(entry.exerciseId, {
              exercise_id: entry.exerciseId,
              exercise_name: entry.name,
              max_weight_kg: weight,
              max_reps: reps,
              best_1rm_kg: est1Rm,
              best_volume_kg: vol,
              best_date: dateIso,
            });
          } else {
            if (weight > prev.max_weight_kg) prev.max_weight_kg = weight;
            if (reps > prev.max_reps) prev.max_reps = reps;
            if (vol > prev.best_volume_kg) prev.best_volume_kg = vol;
            if (est1Rm > prev.best_1rm_kg) {
              prev.best_1rm_kg = est1Rm;
              prev.best_date = dateIso;
            }
            if (!prev.exercise_name && entry.name) prev.exercise_name = entry.name;
          }
        }
      }
    }
    return [...byExercise.values()].sort((a, b) => b.best_1rm_kg - a.best_1rm_kg);
  }

  async getExercisePrs(userId: string, exerciseIdsRaw?: string) {
    let filterIds: Set<number> | undefined;
    if (exerciseIdsRaw && exerciseIdsRaw.trim()) {
      const parsed = exerciseIdsRaw
        .split(',')
        .map(s => Number(s.trim()))
        .filter(n => Number.isInteger(n) && n > 0);
      if (parsed.length > 0) filterIds = new Set(parsed);
    }
    const logs = await this.prisma.workoutDailyLog.findMany({
      where: { userId },
      orderBy: { logDate: 'desc' },
      take: 180,
    });
    const items = await this.computePrMap(logs, filterIds);
    return { items };
  }

  async getWater(userId: string, dateStr?: string) {
    const { iso, date } = this.parseDay(dateStr);
    const row = await this.prisma.waterDailyLog.findUnique({
      where: { userId_logDate: { userId, logDate: date } },
    });
    return {
      log_date: iso,
      amount_ml: row?.amountMl ?? 0,
      target_ml: row?.targetMl ?? 2500,
      updated_at: row?.updatedAt?.toISOString() ?? null,
    };
  }

  async upsertWater(userId: string, dto: UpsertWaterLogDto) {
    const { iso, date } = this.parseDay(dto.log_date);
    const targetMl = dto.target_ml ?? 2500;
    const row = await this.prisma.waterDailyLog.upsert({
      where: { userId_logDate: { userId, logDate: date } },
      create: { userId, logDate: date, amountMl: dto.amount_ml, targetMl },
      update: { amountMl: dto.amount_ml, ...(dto.target_ml !== undefined ? { targetMl } : {}) },
    });
    return {
      id: row.id,
      log_date: iso,
      amount_ml: row.amountMl,
      target_ml: row.targetMl,
      updated_at: row.updatedAt.toISOString(),
    };
  }

  private formatFoodRow(r: any) {
    return {
      ...(r.catalogData as object || {}),
      id: r.id,
      slug: r.slug,
      is_custom: r.isCustom,
      created_by_user_id: r.createdByUserId,
      title: { rendered: r.name },
      featured_image: r.imageUrl || '',
      meta: {
        ...((r.catalogData as any)?.meta || {}),
        calories: r.calories,
        protein: r.protein,
        carbohydrates: r.carbs,
        fat: r.fat,
        serving_size_grams: r.servingSize,
        serving_unit: r.servingUnit,
      },
    };
  }

  async listCustomFoods(userId: string) {
    const rows = await this.prisma.food.findMany({
      where: { isCustom: true, createdByUserId: userId },
      orderBy: { createdAt: 'desc' },
      take: 200,
    });
    return rows.map(r => this.formatFoodRow(r));
  }

  async createCustomFood(userId: string, dto: CreateCustomFoodDto) {
    const name = dto.name.trim();
    const servingSize = dto.serving_size_grams ?? 100;
    const servingUnit = (dto.serving_unit || 'گرم').trim();
    const row = await this.prisma.food.create({
      data: {
        name,
        category: dto.category?.trim() || 'شخصی',
        calories: dto.calories,
        protein: dto.protein,
        carbs: dto.carbs,
        fat: dto.fat,
        servingSize,
        servingUnit,
        isCustom: true,
        createdByUserId: userId,
        catalogData: {
          meta: {
            calories: dto.calories,
            protein: dto.protein,
            carbohydrates: dto.carbs,
            fat: dto.fat,
            serving_size_grams: servingSize,
            serving_unit: servingUnit,
            nutrition_basis: servingSize === 100 && servingUnit === 'گرم' ? 'per_100g' : 'per_serving',
            is_custom: true,
          },
        },
      },
    });
    return this.formatFoodRow(row);
  }

  async deleteCustomFood(userId: string, id: number) {
    if (!Number.isInteger(id) || id <= 0) throw new BadRequestException('شناسه نامعتبر است');
    const result = await this.prisma.food.deleteMany({
      where: { id, isCustom: true, createdByUserId: userId },
    });
    if (result.count !== 1) throw new NotFoundException('غذای شخصی یافت نشد');
    return { deleted: true, id };
  }
}
