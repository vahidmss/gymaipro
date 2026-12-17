import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { DailyLogDto } from './dto/client.dto';
import { assertCanAssignProgram } from '../../common/program-access';
import { AI_TRAINER_ID, STARTER_SOURCE } from './system.constants';
import { RealtimeService } from '../../common/realtime.module';
import { Optional } from '@nestjs/common';
import { FinanceService } from '../finance/finance.service';
import { customCatalogId } from './catalog-write';
import { object } from '../finance/finance.rules';

type LogKind = 'workout' | 'food';
type Query = Record<string, string>;

// Fields editable by the user; identity, roles, points and balances never come
// from this document. Keep preferences used by the existing Flutter editors.
const preferenceFields = new Set([
  'arm_circumference', 'chest_circumference', 'waist_circumference', 'hip_circumference',
  'experience_level', 'preferred_training_days', 'preferred_training_time',
  'fitness_goals', 'medical_conditions', 'dietary_preferences', 'nutrition_goal_mode',
  'target_weight_kg', 'weekly_rate_kg', 'calorie_goal_kcal', 'calorie_goal_source',
  'calorie_goal_updated_at', 'goal_reached_at', 'active_meal_plan_id',
  'is_online', 'last_seen_at', 'last_active_at',
]);

@Injectable()
export class ClientService {
  constructor(private readonly prisma: PrismaService, private readonly events?: RealtimeService, @Optional() private readonly finance?: FinanceService) {}

  profileRow(user: any) {
    const p = user.profile || {};
    return {
      ...(p.clientDetails || {}),
      id: user.id,
      auth_user_id: user.id,
      username: user.username,
      phone_number: user.phone,
      role: user.role.toLowerCase(),
      first_name: p.firstName,
      last_name: p.lastName,
      display_name: p.displayName,
      avatar_url: p.avatarUrl,
      gender: p.gender?.toLowerCase(),
      birth_date: p.birthDate,
      height: p.height,
      weight: p.weight,
      activity_level: p.activityLevel,
      fitness_goal: p.fitnessGoal,
      bio: p.bio,
      total_points: p.points,
      points: p.points,
      streak_days: p.streakDays,
      login_streak: p.streakDays,
      league: p.league,
      active_program_id: p.activeWorkoutProgramId,
      active_session_date: p.activeSessionDate?.toISOString().slice(0, 10) ?? null,
      ...(user.trainerDetail
        ? {
            experience_years:
              user.trainerDetail.experienceYears ??
              (p.clientDetails as any)?.experience_years ??
              0,
            specializations: Array.isArray((p.clientDetails as any)?.specializations)
              ? (p.clientDetails as any).specializations
              : user.trainerDetail.specializations
                ? String(user.trainerDetail.specializations)
                    .split(',')
                    .map((s: string) => s.trim())
                    .filter(Boolean)
                : [],
          }
        : {}),
      created_at: p.createdAt,
      updated_at: p.updatedAt,
    };
  }

  async profiles(userId: string, query: Query = {}) {
    if (Object.keys(query).length) return this.publicProfiles(userId, query);
    const user = await this.prisma.user.findUnique({ where: { id: userId }, include: { profile: true, trainerDetail: true } });
    if (!user) throw new NotFoundException('کاربر یافت نشد');
    const row = this.profileRow(user);
    for (const field of ['id', 'auth_user_id', 'phone_number', 'username']) {
      if (query[field] && query[field] !== row[field]) return [];
      if (query[`${field}_in`]) {
        const values = this.arrayFilter(query[`${field}_in`]);
        if (!values.includes(row[field])) return [];
      }
    }
    return [row];
  }

  private async publicProfiles(userId: string, query: Query) {
    const and: any[] = [{ isActive: true, isBanned: false }];
    for (const field of ['id', 'auth_user_id', 'username', 'phone_number', 'role']) {
      const value = query[field];
      const values = query[`${field}_in`] ? this.arrayFilter(query[`${field}_in`]) : undefined;
      if (!value && !values) continue;
      if (field === 'phone_number') {
        // Phone lookup is only available for the signed-in user's own account.
        and.push({ id: userId, phone: value || { in: values } });
      } else if (field === 'id' || field === 'auth_user_id') {
        const filter = value || { in: values };
        and.push({ OR: [{ id: filter }, { profile: { is: { id: filter } } }] });
      } else {
        if (field === 'role' && (value ? !['ATHLETE', 'TRAINER', 'ADMIN', 'GYM_OWNER'].includes(value.toUpperCase()) : values!.some(v => !['ATHLETE', 'TRAINER', 'ADMIN', 'GYM_OWNER'].includes(v.toUpperCase())))) {
          throw new BadRequestException('role');
        }
        and.push({ [field]: value ? (field === 'role' ? value.toUpperCase() : value) : { in: field === 'role' ? values!.map(v => v.toUpperCase()) : values } });
      }
    }
    if (query.username_ilike) and.push({ username: { contains: query.username_ilike.replace(/%/g, ''), mode: 'insensitive' } });
    if (query.id_neq) and.push({ id: { not: query.id_neq } });
    if (query.role_neq) {
      if (!['ATHLETE', 'TRAINER', 'ADMIN', 'GYM_OWNER'].includes(query.role_neq.toUpperCase())) throw new BadRequestException('role');
      and.push({ role: { not: query.role_neq.toUpperCase() } });
    }
    if (query._or) {
      const fields = { first_name: 'firstName', last_name: 'lastName', display_name: 'displayName' };
      const search = query._or.split(',').map(clause => {
        const match = /^(username|first_name|last_name|display_name)\.ilike\.(.*)$/.exec(clause);
        if (!match) throw new BadRequestException('فیلتر جستجو معتبر نیست');
        const value = { contains: match[2].replace(/%/g, ''), mode: 'insensitive' };
        return match[1] === 'username' ? { username: value } : { profile: { is: { [fields[match[1]]]: value } } };
      });
      and.push({ OR: search });
    }
    // Privacy is enforced by the server, regardless of requested client columns.
    and.push({ OR: [{ id: userId }, { profile: { is: { isPublicProfile: true } } }] });
    const rows = await this.prisma.user.findMany({
      where: { AND: and }, include: { profile: true, trainerDetail: true },
      take: Math.min(100, Math.max(1, Math.floor(Number(query.limit) || 50))),
      skip: Math.max(0, Math.floor(Number(query.offset) || 0)),
      orderBy: { createdAt: query.orderDir === 'asc' ? 'asc' : 'desc' },
    });
    return rows.map(user => user.id === userId ? this.profileRow(user) : {
      id: user.id, auth_user_id: user.id, username: user.username, role: user.role.toLowerCase(),
      first_name: user.profile?.firstName, last_name: user.profile?.lastName,
      display_name: user.profile?.displayName, avatar_url: user.profile?.avatarUrl,
      bio: user.profile?.bio, is_system: user.isSystem,
      ...(user.role === 'TRAINER' ? Object.fromEntries([
        'monthly_training_cost', 'monthly_diet_cost', 'monthly_consulting_cost', 'package_discount_pct', 'package_final_cost',
        'service_training_enabled', 'service_diet_enabled', 'service_consulting_enabled', 'service_package_enabled',
      ].map(key => [key, (user.profile?.clientDetails as any)?.[key]])) : {}),
      points: user.profile?.points, total_points: user.profile?.points, league: user.profile?.league,
      rating: user.trainerDetail?.score ?? 0, review_count: user.trainerDetail?.reviewsCount ?? 0,
      student_count: user.trainerDetail?.activeClientsCount ?? 0,
    });
  }

  async updateProfile(userId: string, body: Record<string, unknown>, targetId?: string) {
    if (targetId && targetId !== userId) throw new ForbiddenException();
    const existing = await this.prisma.profile.findUnique({ where: { userId } });
    if (!existing) throw new NotFoundException('پروفایل یافت نشد');
    const data: Record<string, any> = {};
    const strings = {
      first_name: 'firstName', last_name: 'lastName', display_name: 'displayName',
      avatar_url: 'avatarUrl', activity_level: 'activityLevel', fitness_goal: 'fitnessGoal', bio: 'bio',
    };
    for (const [input, column] of Object.entries(strings)) {
      if (body[input] !== undefined) {
        if (body[input] !== null && typeof body[input] !== 'string') throw new BadRequestException(input);
        data[column] = body[input];
      }
    }
    for (const column of ['height', 'weight']) {
      if (body[column] !== undefined) {
        if (typeof body[column] !== 'number' || !Number.isFinite(body[column]) || Number(body[column]) <= 0) {
          throw new BadRequestException(column);
        }
        data[column] = body[column];
      }
    }
    if (body.gender !== undefined) {
      const gender = String(body.gender).toUpperCase();
      if (!['MALE', 'FEMALE', 'OTHER'].includes(gender)) throw new BadRequestException('gender');
      data.gender = gender;
    }
    if (body.birth_date !== undefined) data.birthDate = body.birth_date === null ? null : this.date(String(body.birth_date));
    if ('firstName' in data || 'lastName' in data) {
      data.displayName = [data.firstName ?? existing.firstName, data.lastName ?? existing.lastName].filter(Boolean).join(' ');
    }
    const details = { ...((existing.clientDetails || {}) as Record<string, unknown>) };
    for (const field of preferenceFields) {
      if (body[field] !== undefined) details[field] = body[field];
    }
    const priceFields = ['monthly_training_cost', 'monthly_diet_cost', 'monthly_consulting_cost', 'package_discount_pct', 'package_final_cost'];
    const serviceFields = ['service_training_enabled', 'service_diet_enabled', 'service_consulting_enabled', 'service_package_enabled'];
    const trainerMetaUpdated = body.experience_years !== undefined || body.specializations !== undefined;
    const pricingUpdated = [...priceFields, ...serviceFields].some(field => body[field] !== undefined);
    let parsedExperienceYears: number | undefined;
    let parsedSpecializationsList: string[] | undefined;

    if (pricingUpdated || trainerMetaUpdated) {
      const owner = await this.prisma.user.findUniqueOrThrow({ where: { id: userId } });
      if (owner.role !== 'TRAINER' || owner.isSystem) throw new ForbiddenException('تنظیمات مربی فقط برای مربی مجاز است');
      if (body.experience_years !== undefined) {
        const exp = Number(body.experience_years);
        if (!Number.isFinite(exp) || exp < 0 || exp > 60) throw new BadRequestException('سابقه مربیگری نامعتبر است');
        parsedExperienceYears = Math.floor(exp);
        details.experience_years = parsedExperienceYears;
      }
      if (body.specializations !== undefined) {
        const list = Array.isArray(body.specializations)
          ? body.specializations.map(String).map(s => s.trim()).filter(Boolean)
          : typeof body.specializations === 'string'
            ? body.specializations.split(',').map(s => s.trim()).filter(Boolean)
            : null;
        if (!list) throw new BadRequestException('تخصص‌های مربی نامعتبر است');
        parsedSpecializationsList = list.slice(0, 12);
        details.specializations = parsedSpecializationsList;
      }
    }
    if (pricingUpdated) {
      for (const field of priceFields) {
        if (body[field] === undefined) continue;
        const value = body[field];
        if (typeof value !== 'number' || !Number.isSafeInteger(value) || value < 0 || value > (field === 'package_discount_pct' ? 100 : 50000000)) throw new BadRequestException('قیمت یا تخفیف خدمت نامعتبر است');
        details[field] = value;
      }
      for (const field of serviceFields) {
        if (body[field] === undefined) continue;
        if (typeof body[field] !== 'boolean') throw new BadRequestException('وضعیت خدمت نامعتبر است');
        details[field] = body[field];
      }
      if (body.monthly_consulting_cost === undefined && !Number(details.monthly_consulting_cost || 0)) {
        details.monthly_consulting_cost = Math.floor(Number(details.monthly_training_cost || 0) / 2);
      }
      details.package_final_cost = Math.floor((Number(details.monthly_training_cost || 0) + Number(details.monthly_diet_cost || 0)) * (1 - Number(details.package_discount_pct || 0) / 100));
    }
    data.clientDetails = details;
    if (body.username !== undefined && (typeof body.username !== 'string' || !/^[a-zA-Z0-9_]{3,20}$/.test(body.username))) {
      throw new BadRequestException('username');
    }
    await this.prisma.$transaction(async (tx) => {
      if ('active_program_id' in body) {
        if (body.active_program_id !== null) {
          if (typeof body.active_program_id !== 'string') throw new BadRequestException('active_program_id');
          const owned = await tx.workoutProgram.findFirst({ where: { id: body.active_program_id, athleteId: userId, isExpired: false } });
          if (!owned || (owned.clientDocument as any)?.is_deleted) throw new ForbiddenException('برنامه متعلق به شما نیست یا قابل فعال‌سازی نیست');
        }
        data.activeWorkoutProgramId = body.active_program_id;
        data.activeSessionDate = null;
      }
      if (body.active_session_date !== undefined) {
        data.activeSessionDate = body.active_session_date === null ? null : this.date(String(body.active_session_date));
        if (data.activeSessionDate && !(data.activeWorkoutProgramId === undefined ? existing.activeWorkoutProgramId : data.activeWorkoutProgramId)) throw new BadRequestException('ابتدا یک برنامه را فعال کنید');
      }
      await tx.profile.update({ where: { userId }, data });
      if (pricingUpdated || trainerMetaUpdated) {
        const trainingFee = Number(details.monthly_training_cost || 0);
        const dietFee = Number(details.monthly_diet_cost || 0);
        const trainerPatch: Record<string, any> = {};
        if (pricingUpdated) {
          trainerPatch.monthlyFee = trainingFee;
          trainerPatch.workoutProgramFee = trainingFee;
          trainerPatch.mealPlanFee = dietFee;
        }
        if (parsedExperienceYears !== undefined) {
          trainerPatch.experienceYears = parsedExperienceYears;
        }
        if (parsedSpecializationsList !== undefined) {
          trainerPatch.specializations = parsedSpecializationsList.join(', ');
        }
        await tx.trainerDetail.upsert({
          where: { userId },
          create: {
            userId,
            monthlyFee: trainingFee,
            workoutProgramFee: trainingFee,
            mealPlanFee: dietFee,
            ...(parsedExperienceYears !== undefined ? { experienceYears: parsedExperienceYears } : {}),
            ...(parsedSpecializationsList !== undefined ? { specializations: parsedSpecializationsList.join(', ') } : {}),
          },
          update: trainerPatch,
        });
      }
      if (body.username !== undefined) await tx.user.update({ where: { id: userId }, data: { username: body.username as string } });
    });
    return (await this.profiles(userId))[0];
  }

  async exercises(query: Query = {}) {
    const published = (await this.prisma.clientDocument.findMany({ where: { kind: 'custom_exercises',
      user: { isActive: true, isBanned: false, role: { in: ['TRAINER', 'ADMIN'] } } } })).filter(r => object(r.data).is_public === true && object(r.data).approved === true);
    const publicIds = published.map(r => customCatalogId(r.id));
    const rows = await this.prisma.exercise.findMany({ where: {
      ...(query.id ? { id: Number(query.id) } : {}),
      ...(query.id_in ? { id: { in: this.arrayFilter(query.id_in).map(Number) } } : {}),
      ...(query.main_muscle ? { mainMuscle: query.main_muscle } : {}),
      OR: [{ isCustom: false }, { isCustom: true, id: { in: publicIds } }],
    }, orderBy: { id: 'asc' }, take: Math.min(1000, Math.max(1, Number(query.limit) || 1000)) });
    return rows.filter(r => object(r.catalogData).is_deleted !== true && (!r.isCustom || published.some(p => p.id === object(r.catalogData).source_custom_id && p.userId === r.createdById))).map(r => ({ ...(r.catalogData as object || {}),
      id: r.id, name: r.name, main_muscle: r.mainMuscle, secondary_muscles: r.secondaryMuscles,
      difficulty: r.difficulty, equipment: r.equipment, exercise_type: r.exerciseType,
      short_description: r.shortDescription, detailed_description: r.detailedDescription,
      tips: r.tips, image_url: r.imageUrl, video_url: r.videoUrl,
      movement_pattern: r.movementPattern, target_area: r.targetArea, muscle_targets_json: r.muscleTargets,
      met: r.met, calories_per_1000kg: r.caloriesPer1000kg,
    }));
  }

  async foods(query: Query = {}, userId?: string) {
    const where: Record<string, any> = userId
      ? { OR: [{ isCustom: false }, { createdByUserId: userId }] }
      : { isCustom: false };
    if (query.id) where.id = Number(query.id);
    const rows = await this.prisma.food.findMany({
      where,
      orderBy: { id: 'asc' },
      take: Math.min(2000, Math.max(1, Number(query.limit) || 2000)),
    });
    return rows.map(r => ({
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
    }));
  }

  async installStarter(userId: string, body: Record<string, any>) {
    const program = body.data;
    if (!program || program.generated_by !== STARTER_SOURCE || program.starter_version !== 7 ||
        !Array.isArray(program.sessions) || program.sessions.length !== 3 ||
        typeof body.program_name !== 'string' || !body.program_name.trim() || body.program_name.length > 150) {
      throw new BadRequestException('ساختار برنامه مبتدی معتبر نیست');
    }
    const exerciseIds = new Set<number>();
    for (const session of program.sessions) {
      if (!session || !Array.isArray(session.exercises) || session.exercises.length < 5 || session.exercises.length > 12) throw new BadRequestException('جلسه ناقص است');
      for (const exercise of session.exercises) {
        if (!Number.isInteger(exercise?.exercise_id) || !Array.isArray(exercise.sets) || !exercise.sets.length || exercise.sets.length > 6) throw new BadRequestException('حرکت نامعتبر است');
        exerciseIds.add(exercise.exercise_id);
      }
    }
    const count = await this.prisma.exercise.count({ where: { id: { in: [...exerciseIds] }, isCustom: false } });
    if (count !== exerciseIds.size) throw new BadRequestException('حرکت در کاتالوگ یافت نشد');
    return this.prisma.$transaction(async tx => {
      // Serialize installs/enrollment for this athlete, including simultaneous taps.
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${userId} FOR UPDATE`;
      const coach = await tx.user.findUnique({ where: { id: AI_TRAINER_ID } });
      if (!coach?.isSystem || coach.username !== 'gymai_trainer') throw new NotFoundException('مربی سیستمی آماده نشده است');
      let row = await tx.workoutProgram.findUnique({ where: { athleteId_sourceKey: { athleteId: userId, sourceKey: STARTER_SOURCE } } });
      if (!row) {
        row = await tx.workoutProgram.create({ data: { title: body.program_name.trim(), athleteId: userId,
          trainerId: AI_TRAINER_ID, sourceKey: STARTER_SOURCE, isAiGenerated: true,
          clientDocument: { data: program, sent_at: new Date().toISOString(), expiry_date: null, is_deleted: false },
        } });
      } else if ((row.clientDocument as any)?.is_deleted || Number((row.clientDocument as any)?.data?.starter_version || 0) < program.starter_version) {
        row = await tx.workoutProgram.update({ where: { id: row.id }, data: { title: body.program_name.trim(),
          clientDocument: { data: program, sent_at: new Date().toISOString(), expiry_date: null, is_deleted: false } } });
      }
      return this.activateStarterTransaction(tx, userId, row);
    });
  }

  async activateStarter(userId: string, programId: string) {
    if (typeof programId !== 'string') throw new BadRequestException('program_id');
    return this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${userId} FOR UPDATE`;
      const row = await tx.workoutProgram.findFirst({ where: { id: programId, athleteId: userId, sourceKey: STARTER_SOURCE, trainerId: AI_TRAINER_ID } });
      if (!row || (row.clientDocument as any)?.is_deleted) throw new NotFoundException('برنامه مبتدی یافت نشد');
      return this.activateStarterTransaction(tx, userId, row);
    });
  }

  private async activateStarterTransaction(tx: any, userId: string, row: any) {
    const key = { trainerId: AI_TRAINER_ID, athleteId: userId };
    const previous = await tx.trainerClientRelation.findUnique({ where: { trainerId_athleteId: key } });
    await tx.trainerClientRelation.upsert({ where: { trainerId_athleteId: key },
      create: { ...key, status: 'ACCEPTED', startDate: new Date() }, update: { status: 'ACCEPTED', endDate: null } });
    await tx.profile.update({ where: { userId }, data: { activeWorkoutProgramId: row.id, activeSessionDate: null } });
    const activeClientsCount = await tx.trainerClientRelation.count({ where: { trainerId: AI_TRAINER_ID, status: 'ACCEPTED' } });
    await tx.trainerDetail.update({ where: { userId: AI_TRAINER_ID }, data: { activeClientsCount } });
    return { program: this.programRow('workout', row), is_new_student: previous?.status !== 'ACCEPTED' };
  }

  private arrayFilter(value: string): string[] {
    try {
      const parsed = JSON.parse(value);
      if (Array.isArray(parsed)) return parsed.map(String);
    } catch {}
    return value.split(',');
  }

  private date(value: string): Date {
    const day = value.slice(0, 10);
    const parsed = new Date(`${day}T00:00:00.000Z`);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || Number.isNaN(parsed.getTime()) || parsed.toISOString().slice(0, 10) !== day) {
      throw new BadRequestException('تاریخ نامعتبر است');
    }
    return parsed;
  }

  // Only these two explicit resources are exposed, always scoped to the JWT user.
  private logs(kind: LogKind): any {
    return kind === 'workout' ? this.prisma.workoutDailyLog : this.prisma.foodDailyLog;
  }

  private logRow(kind: LogKind, row: any) {
    return {
      id: row.id, user_id: row.userId,
      log_date: row.logDate.toISOString().slice(0, 10),
      ...(kind === 'workout' ? { sessions: row.sessions } : { meals: row.meals, supplements: row.supplements }),
      created_at: row.createdAt, updated_at: row.updatedAt,
    };
  }

  async dailyLogs(kind: LogKind, userId: string, query: Query = {}) {
    if (query.user_id && query.user_id !== userId) return [];
    const where: Record<string, any> = { userId };
    if (query.id) where.id = query.id;
    const range: Record<string, Date> = {};
    for (const [filter, op] of Object.entries({ log_date: 'equals', log_date_gte: 'gte', log_date_lte: 'lte', log_date_gt: 'gt', log_date_lt: 'lt' })) {
      if (query[filter]) range[op] = this.date(query[filter]);
    }
    if (Object.keys(range).length) where.logDate = range;
    const limit = Math.min(1000, Math.max(1, Number(query.limit) || 365));
    const offset = Math.max(0, Number(query.offset) || 0);
    const rows = await this.logs(kind).findMany({
      where, take: Math.floor(limit), skip: Math.floor(offset),
      orderBy: { logDate: query.orderDir === 'asc' ? 'asc' : 'desc' },
    });
    return rows.map((row: any) => this.logRow(kind, row));
  }

  private hasMeaningfulDailyLogContent(kind: LogKind, data: Record<string, any>): boolean {
    if (kind === 'workout') {
      const sessions = Array.isArray(data.sessions) ? data.sessions : [];
      return sessions.some((s: any) => Array.isArray(s?.exercises) && s.exercises.length > 0);
    }
    const meals = Array.isArray(data.meals) ? data.meals : [];
    const supplements = Array.isArray(data.supplements) ? data.supplements : [];
    return meals.some((m: any) => Array.isArray(m?.foods) && m.foods.length > 0) ||
      supplements.some((s: any) => s?.followedPlan === true || s?.followed_plan === true);
  }

  private async touchDailyStreak(userId: string, logDate: Date, kind: LogKind) {
    try {
      const profile = await this.prisma.profile.findUnique({
        where: { userId },
        select: { streakDays: true, lastActivityDate: true },
      });
      if (!profile) return;
      const dayIso = logDate.toISOString().slice(0, 10);
      const lastIso = profile.lastActivityDate?.toISOString().slice(0, 10);
      if (lastIso === dayIso) return;
      const prevDay = new Date(logDate.getTime() - 86400000).toISOString().slice(0, 10);
      const nextStreak = lastIso === prevDay ? (profile.streakDays || 0) + 1 : 1;
      const bonusPoints = kind === 'workout' ? 20 : 5;
      await this.prisma.profile.update({
        where: { userId },
        data: {
          streakDays: nextStreak,
          lastActivityDate: logDate,
          points: { increment: bonusPoints },
        },
      });
    } catch {
      // Streak sync is best-effort and must never fail log persistence
    }
  }

  async saveDailyLog(kind: LogKind, userId: string, dto: DailyLogDto, id?: string) {
    if (dto.user_id && dto.user_id !== userId) throw new ForbiddenException();
    const model = this.logs(kind);
    const content = kind === 'workout' ? { sessions: dto.sessions } : { meals: dto.meals, supplements: dto.supplements };
    const data: Record<string, any> = Object.fromEntries(Object.entries(content).filter(([, value]) => value !== undefined));
    if (id) {
      const existing = await model.findFirst({ where: { id, userId } });
      if (!existing) throw new NotFoundException();
      if (dto.log_date) data.logDate = this.date(dto.log_date);
      const result = await model.updateMany({ where: { id, userId }, data });
      if (result.count !== 1) throw new NotFoundException();
      const updated = await model.findFirstOrThrow({ where: { id, userId } });
      if (this.hasMeaningfulDailyLogContent(kind, data)) {
        await this.touchDailyStreak(userId, updated.logDate, kind);
      }
      return this.logRow(kind, updated);
    }
    if (!dto.log_date || (kind === 'workout' ? !dto.sessions : !dto.meals)) {
      throw new BadRequestException('تاریخ و محتوای روز الزامی است');
    }
    const logDate = this.date(dto.log_date);
    const row = await model.upsert({
      where: { userId_logDate: { userId, logDate } },
      create: { ...data, ...(dto.id ? { id: dto.id } : {}), userId, logDate },
      update: data,
    });
    if (this.hasMeaningfulDailyLogContent(kind, data)) {
      await this.touchDailyStreak(userId, logDate, kind);
    }
    return this.logRow(kind, row);
  }

  async deleteDailyLog(kind: LogKind, userId: string, id: string) {
    const result = await this.logs(kind).deleteMany({ where: { id, userId } });
    if (result.count !== 1) throw new NotFoundException();
    return { id };
  }

  async deleteDailyLogByQuery(kind: LogKind, userId: string, query: Query = {}) {
    if (query.user_id && query.user_id !== userId) throw new ForbiddenException();
    const where: Record<string, any> = { userId };
    if (query.id) {
      where.id = query.id;
    } else if (query.log_date) {
      where.logDate = this.date(query.log_date);
    } else {
      throw new BadRequestException('شناسه یا تاریخ لاگ الزامی است');
    }
    const result = await this.logs(kind).deleteMany({ where });
    return { deleted: result.count };
  }

  private programs(kind: LogKind): any {
    return kind === 'workout' ? this.prisma.workoutProgram : this.prisma.mealPlan;
  }

  programRow(kind: LogKind, row: any) {
    return {
      is_deleted: false,
      ...(row.clientDocument || {}),
      id: row.id, user_id: row.athleteId, trainer_id: row.trainerId,
      [kind === 'workout' ? 'program_name' : 'plan_name']: row.title,
      created_at: row.createdAt, updated_at: row.updatedAt,
    };
  }

  async listPrograms(kind: LogKind, userId: string, query: Query = {}) {
    const rows = await this.programs(kind).findMany({
      where: { OR: [{ athleteId: userId }, { trainerId: userId }] },
      orderBy: { createdAt: query.orderDir === 'asc' ? 'asc' : 'desc' },
    });
    const filtered = rows.map((row: any) => this.programRow(kind, row)).filter((row: any) => {
      for (const [key, value] of Object.entries(query)) {
        if (['limit', 'offset', 'orderBy', 'orderDir', '_or'].includes(key)) continue;
        if (key.endsWith('_in')) {
          if (!this.arrayFilter(value).includes(String(row[key.slice(0, -3)]))) return false;
        } else if (key.endsWith('_not_is')) {
          const field = key.slice(0, -7);
          if (String(row[field] ?? 'null') === String(value || 'null')) return false;
        } else if (key.endsWith('_is')) {
          if (String(row[key.slice(0, -3)] ?? 'null') !== String(value || 'null')) return false;
        } else if (String(row[key] ?? 'null') !== String(value)) return false;
      }
      return true;
    });
    const offset = Math.max(0, Number(query.offset) || 0);
    return filtered.slice(offset, query.limit ? offset + Math.max(1, Math.min(1000, Number(query.limit) || 100)) : undefined);
  }

  async saveProgram(kind: LogKind, userId: string, body: Record<string, any>, id?: string) {
    const model = this.programs(kind);
    let existing: any;
    if (id) {
      existing = await model.findFirst({ where: { id, OR: [{ athleteId: userId }, { trainerId: userId }] } });
      if (!existing) throw new NotFoundException();
      if (body.user_id && body.user_id !== existing.athleteId) throw new ForbiddenException();
    }
    const athleteId = existing?.athleteId || body.user_id || userId;
    if (!existing && athleteId !== userId) {
      await assertCanAssignProgram(this.prisma, userId, athleteId);
    }
    const isSelfAiProgram = athleteId === userId && body.trainer_id === AI_TRAINER_ID;
    if (body.trainer_id && !isSelfAiProgram && body.trainer_id !== existing?.trainerId && body.trainer_id !== (athleteId !== userId ? userId : null)) {
      throw new ForbiddenException('انتساب مربی از این مسیر مجاز نیست');
    }
    const document = { ...(existing?.clientDocument || {}), ...body };
    const title = document[kind === 'workout' ? 'program_name' : 'plan_name'] || document.title || existing?.title;
    if (typeof title !== 'string' || !title.trim()) throw new BadRequestException('نام برنامه الزامی است');
    const data = { title, clientDocument: document };
    let notify = false;
    const row = await this.prisma.$transaction(async tx => {
      if (athleteId !== userId) {
        await tx.$queryRawUnsafe('SELECT id FROM users WHERE id IN ($1,$2) ORDER BY id FOR UPDATE', userId, athleteId);
        await assertCanAssignProgram(tx, userId, athleteId);
      }
      const delegate: any = kind === 'workout' ? tx.workoutProgram : tx.mealPlan;
      const saved = existing
      ? await delegate.update({ where: { id: existing.id }, data })
      : await delegate.create({ data: {
        ...data, athleteId, trainerId: athleteId !== userId ? userId : null,
        ...(typeof body.id === 'string' && body.id ? { id: body.id } : {}),
      } });
      if (kind === 'workout' && document.is_deleted === true) {
        await tx.profile.updateMany({ where: { activeWorkoutProgramId: saved.id }, data: { activeWorkoutProgramId: null, activeSessionDate: null } });
      }
      if (athleteId !== userId && document.sent_at && document.is_deleted !== true && document.sent_at !== existing?.clientDocument?.sent_at) {
        await tx.notification.create({ data: { userId: athleteId, title: 'برنامه جدید از مربی',
          body: title, type: 'PROGRAM', data: { program_id: saved.id, program_type: kind, trainer_id: userId } } });
        notify = true;
      }
      return saved;
    });
    if (notify) this.events?.user(athleteId, 'notification_changed', { refresh: true });
      if (this.finance && athleteId !== userId && document.sent_at && document.is_deleted !== true) {
        const purchase = await this.prisma.trainerPurchase.findFirst({ where: { trainerId: userId, userId: athleteId,
          status: { in: ['paid', 'active'] }, serviceType: { in: [kind === 'food' ? 'diet' : 'training', 'package'] },
          order: { status: 'completed' }, OR: [{ programSentAt: null, createdAt: { lte: row.createdAt } }, { programId: row.id },
            { metadata: { path: ['deliveries', kind === 'food' ? 'diet' : 'training'], equals: row.id } }] }, orderBy: { createdAt: 'asc' } });
        if (purchase) await this.finance.deliver(userId, purchase.id, { programId: row.id, programKind: kind });
      }
    return this.programRow(kind, row);
  }

  async deleteProgram(kind: LogKind, userId: string, id: string) {
    await this.prisma.$transaction(async tx => {
      const delegate: any = kind === 'workout' ? tx.workoutProgram : tx.mealPlan;
      const row = await delegate.findFirst({ where: { id, OR: [{ athleteId: userId }, { trainerId: userId }] } });
      if (!row) throw new NotFoundException();
      if (row.athleteId !== userId) {
        await assertCanAssignProgram(tx as any, userId, row.athleteId);
      }
      const deliveryKey = kind === 'food' ? 'diet' : 'training';
      const [linkedPurchase, linkedPendingOrder] = await Promise.all([
        tx.trainerPurchase.findFirst({
          where: {
            order: { status: 'completed' },
            OR: [
              { programId: row.id },
              { metadata: { path: ['deliveries', deliveryKey], equals: row.id } },
            ],
          },
          select: { id: true },
        }),
        tx.financeOrder.findFirst({
          where: {
            programId: row.id,
            status: { in: ['pending', 'processing'] },
          },
          select: { id: true },
        }),
      ]);
      if (linkedPurchase || linkedPendingOrder) {
        throw new BadRequestException('برنامه متصل به خرید یا سفارش فعال قابل حذف نیست');
      }
      if (kind === 'workout') await tx.profile.updateMany({ where: { activeWorkoutProgramId: id }, data: { activeWorkoutProgramId: null, activeSessionDate: null } });
      await delegate.delete({ where: { id: row.id } });
    });
    return { id };
  }
}
