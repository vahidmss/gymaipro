import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { DailyLogDto } from './dto/client.dto';

type LogKind = 'workout' | 'food';
type Query = Record<string, string>;

// Fields editable by the user; identity, roles, points and balances never come
// from this document. Keep preferences used by the existing Flutter editors.
const preferenceFields = new Set([
  'arm_circumference', 'chest_circumference', 'waist_circumference', 'hip_circumference',
  'experience_level', 'preferred_training_days', 'preferred_training_time',
  'fitness_goals', 'medical_conditions', 'dietary_preferences', 'nutrition_goal_mode',
  'target_weight_kg', 'weekly_rate_kg', 'calorie_goal_kcal', 'calorie_goal_source',
  'calorie_goal_updated_at', 'goal_reached_at', 'is_online', 'last_seen_at', 'last_active_at',
]);

@Injectable()
export class ClientService {
  constructor(private readonly prisma: PrismaService) {}

  private profileRow(user: any) {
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
      league: p.league,
      created_at: p.createdAt,
      updated_at: p.updatedAt,
    };
  }

  async profiles(userId: string, query: Query = {}) {
    const user = await this.prisma.user.findUnique({ where: { id: userId }, include: { profile: true } });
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
    data.clientDetails = details;
    if (body.username !== undefined && (typeof body.username !== 'string' || !/^[a-zA-Z0-9_]{3,20}$/.test(body.username))) {
      throw new BadRequestException('username');
    }
    await this.prisma.$transaction(async (tx) => {
      await tx.profile.update({ where: { userId }, data });
      if (body.username !== undefined) await tx.user.update({ where: { id: userId }, data: { username: body.username as string } });
    });
    return (await this.profiles(userId))[0];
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
      return this.logRow(kind, await model.findFirstOrThrow({ where: { id, userId } }));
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
    return this.logRow(kind, row);
  }

  async deleteDailyLog(kind: LogKind, userId: string, id: string) {
    const result = await this.logs(kind).deleteMany({ where: { id, userId } });
    if (result.count !== 1) throw new NotFoundException();
    return { id };
  }

  private programs(kind: LogKind): any {
    return kind === 'workout' ? this.prisma.workoutProgram : this.prisma.mealPlan;
  }

  private programRow(kind: LogKind, row: any) {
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
      const relation = await this.prisma.trainerClientRelation.findFirst({
        where: { trainerId: userId, athleteId, status: 'ACCEPTED' },
      });
      if (!relation) throw new ForbiddenException('ارتباط مربی و ورزشکار تایید نشده است');
    }
    const document = { ...(existing?.clientDocument || {}), ...body };
    const title = document[kind === 'workout' ? 'program_name' : 'plan_name'] || document.title;
    if (typeof title !== 'string' || !title.trim()) throw new BadRequestException('نام برنامه الزامی است');
    const data = { title, clientDocument: document };
    const row = existing
      ? await model.update({ where: { id: existing.id }, data })
      : await model.create({ data: {
        ...data, athleteId, trainerId: athleteId !== userId ? userId : null,
        ...(typeof body.id === 'string' && body.id ? { id: body.id } : {}),
      } });
    return this.programRow(kind, row);
  }

  async deleteProgram(kind: LogKind, userId: string, id: string) {
    const result = await this.programs(kind).deleteMany({ where: { id, OR: [{ athleteId: userId }, { trainerId: userId }] } });
    if (!result.count) throw new NotFoundException();
    return { id };
  }
}
