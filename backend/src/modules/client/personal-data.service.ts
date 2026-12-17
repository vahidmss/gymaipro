import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'crypto';
import { PrismaService } from '../../prisma/prisma.service';

// This allowlist contains user-owned settings and editor snapshots, never balances, roles or entitlements.
export const PRIVATE_RESOURCES: Record<string, string[]> = {
  coach_chat_messages: ['id'], coach_memories: ['memory_key'], coach_conversation_states: ['state_id'],
  coach_conversation_summaries: [], progress_analyses: ['id'], user_notification_settings: [],
  device_tokens: ['token'], confidential_user_info: [],
  user_exercise_favorites: ['exercise_id'], user_exercise_likes: ['exercise_id'], user_food_favorites: ['food_id'],
  user_food_likes: ['food_id'], user_music_likes: ['music_id'], client_crash_reports: ['id'],
  user_activity_tracking: ['activity_date'], article_reads: ['article_id'],
};
@Injectable()
export class PersonalDataService {
  constructor(private prisma: PrismaService) {}
  private resource(kind: string) { if (!(kind in PRIVATE_RESOURCES)) throw new NotFoundException(); }
  private async owner(kind: string, userId: string, requested?: string) {
    this.resource(kind);
    if (!requested || requested === userId) return userId;
    if (kind === 'confidential_user_info') {
      const actor = await this.prisma.user.findUnique({ where: { id: userId }, select: { role: true } });
      const relation = await this.prisma.trainerClientRelation.findFirst({ where: { trainerId: userId, athleteId: requested, status: 'ACCEPTED' } });
      if (actor?.role === 'TRAINER' && relation) return requested;
    }
    throw new ForbiddenException();
  }
  private row(row: any) { return { ...row.data, id: PRIVATE_RESOURCES[row.kind]?.includes('id') ? row.key : row.id, user_id: row.userId, created_at: row.createdAt.toISOString(), updated_at: row.updatedAt.toISOString() }; }
  private matches(row: any, query: any) {
    for (const [name, value] of Object.entries(query)) {
      if (['limit', 'offset', 'orderBy', 'orderDir', 'user_id', 'on_conflict'].includes(name)) continue;
      const m = name.match(/^(.*)_(gte|lte|gt|lt|in|neq|not_is)$/);
      const field = m ? m[1] : name, op = m?.[2] || 'eq';
      if (!/^[a-zA-Z][a-zA-Z0-9_]*$/.test(field)) throw new BadRequestException('Invalid filter');
      const actual = row[field];
      const v = value === 'null' ? null : value;
      if (op === 'eq' && String(actual ?? null) !== String(v)) return false;
      if (op === 'neq' && String(actual ?? null) === String(v)) return false;
      if (op === 'not_is' && (v !== null || actual == null)) return false;
      if (op === 'in') { let values: any; try { values = JSON.parse(String(value)); } catch { throw new BadRequestException('Invalid array filter'); } if (!Array.isArray(values) || !values.map(String).includes(String(actual))) return false; }
      if (op === 'gte' && !(actual >= v) || op === 'lte' && !(actual <= v) || op === 'gt' && !(actual > v) || op === 'lt' && !(actual < v)) return false;
    }
    return true;
  }
  async list(kind: string, userId: string, query: any) {
    const requestedOwner = query.user_id || (kind === 'confidential_user_info' ? query.profile_id : undefined);
    const owner = await this.owner(kind, userId, requestedOwner);
    const rows = (await this.prisma.clientDocument.findMany({ where: { kind, userId: owner }, take: 5000, orderBy: { updatedAt: 'desc' } }))
      .map(r => this.row(r)).filter(r => this.matches(r, query));
    const field = query.orderBy || 'created_at';
    rows.sort((a, b) => { const x = a[field], y = b[field]; const n = x === y ? 0 : x == null ? -1 : y == null ? 1 : x < y ? -1 : 1; return query.orderDir === 'asc' ? n : -n; });
    const offset = Math.max(0, Number(query.offset) || 0), limit = Math.min(1000, Math.max(1, Number(query.limit) || 500));
    return rows.slice(offset, offset + limit);
  }
  private async validate(kind: string, body: any, userId: string, tx: any) {
    if (!body || typeof body !== 'object' || Array.isArray(body) || JSON.stringify(body).length > 512000) throw new BadRequestException('Invalid document');
    if (body.user_id && body.user_id !== userId) throw new ForbiddenException();
    if (kind === 'progress_analyses' && (typeof body.analysis_result !== 'string' || !Number.isInteger(body.period_days) || body.period_days < 1 || body.period_days > 366 || !Number.isFinite(Date.parse(body.analysis_date)))) throw new BadRequestException('Invalid analysis');
    if (kind.startsWith('user_exercise_') && (!Number.isInteger(body.exercise_id) || !await tx.exercise.findUnique({ where: { id: body.exercise_id } }))) throw new BadRequestException('Unknown exercise');
    if (kind.startsWith('user_food_') && (!Number.isInteger(body.food_id) || !await tx.food.findUnique({ where: { id: body.food_id } }))) throw new BadRequestException('Unknown food');
    for (const field of PRIVATE_RESOURCES[kind]) if (body[field] == null && field !== 'id' && field !== 'memory_key') throw new BadRequestException('Missing ' + field);
  }
  async save(kind: string, userId: string, input: any, id?: string) {
    this.resource(kind);
    const items = Array.isArray(input) ? input : [input];
    if (!items.length || items.length > 100) throw new BadRequestException();
    const rows = await this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${userId} FOR UPDATE`;
      const saved = [];
      for (const item of items) {
        const previous = id ? await tx.clientDocument.findFirst({ where: { userId, kind, OR: [{ id }, { key: id }] } }) : null;
        if (id && !previous) throw new NotFoundException();
        const body = { ...(previous?.data as any || {}), ...item };
        await this.validate(kind, body, userId, tx);
        const fields = PRIVATE_RESOURCES[kind];
        const key = previous?.key || (fields.length ? fields.map(f => String(body[f] ?? (f === 'id' ? randomUUID() : 'default'))).join(':') : 'singleton');
        const { user_id, created_at, updated_at, id: incomingId, ...data } = body;
        const row = await tx.clientDocument.upsert({ where: { userId_kind_key: { userId, kind, key } },
          create: { userId, kind, key, data, ...(incomingId && /^[0-9a-f-]{36}$/i.test(incomingId) ? { id: incomingId } : {}) }, update: { data } });
        saved.push(this.row(row));
      }
      return saved;
    });
    return Array.isArray(input) ? rows : rows[0];
  }
  async updateWhere(kind: string, userId: string, body: any, query: any) {
    if ((query.user_id && query.user_id !== userId) || (body.user_id && body.user_id !== userId)) throw new ForbiddenException();
    if (!Object.keys(query).some(k => !['limit', 'offset', 'orderBy', 'orderDir'].includes(k))) throw new BadRequestException('A scoped update is required');
    const rows = await this.list(kind, userId, { ...query, limit: 101 });
    if (rows.length > 100) throw new BadRequestException('Too many rows');
    if (!rows.length) return [];
    return this.save(kind, userId, rows.map(row => ({ ...row, ...body, id: row.id, user_id: userId })));
  }
  async remove(kind: string, userId: string, id: string | undefined, query: any) {
    this.resource(kind);
    if (query.user_id && query.user_id !== userId) throw new ForbiddenException();
    if (!id && Object.keys(query).filter(k => !['user_id', 'limit', 'offset'].includes(k)).length === 0 && query.user_id !== userId) throw new BadRequestException('A scoped delete is required');
    const rows = await this.list(kind, userId, { ...query, ...(id ? { id } : {}), limit: 1000 });
    await this.prisma.clientDocument.deleteMany({ where: { kind, userId, OR: [{ id: { in: rows.map(r => r.id) } }, { key: { in: rows.map(r => r.id) } }] } });
    return rows;
  }
  async likes(kind: string, query: any) {
    if (!['exercise', 'food'].includes(kind)) throw new NotFoundException();
    const field = kind + '_id';
    let ids: any[] = query[field] ? [query[field]] : [];
    if (query[field + '_in']) { try { ids = JSON.parse(query[field + '_in']); } catch { throw new BadRequestException(); } }
    if (!Array.isArray(ids) || ids.length > 1000 || ids.some(id => !Number.isInteger(Number(id)) || Number(id) <= 0)) throw new BadRequestException();
    const counts = await this.prisma.clientDocument.groupBy({ by: ['key'], where: { kind: 'user_' + kind + '_likes', ...(ids.length ? { key: { in: ids.map(String) } } : {}) }, _count: { _all: true }, take: 1000, orderBy: { key: 'asc' } });
    return counts.map(c => ({ [field]: Number(c.key), total_likes: c._count._all }));
  }
  private metric(r: any) {
    const date = r.recordedAt;
    const day = Math.floor((Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()) - Date.UTC(date.getUTCFullYear(), 0, 1)) / 86400000);
    return { ...r, user_id: r.userId, recorded_at: date.toISOString(), year: date.getUTCFullYear(), week_number: Math.ceil((day + 1) / 7) };
  }
  async weights(userId: string, query: any) {
    if (query.user_id && query.user_id !== userId) throw new ForbiddenException();
    const where: any = { userId, ...(query.id ? { id: query.id } : {}) };
    const date: any = {};
    for (const op of ['gte', 'lte', 'gt', 'lt']) if (query['recorded_at_' + op]) { const d = new Date(query['recorded_at_' + op]); if (!Number.isFinite(d.getTime())) throw new BadRequestException(); date[op] = d; }
    if (Object.keys(date).length) where.recordedAt = date;
    return (await this.prisma.physicalMetric.findMany({ where, take: Math.min(1000, Math.max(1, Number(query.limit) || 500)), skip: Math.max(0, Number(query.offset) || 0), orderBy: { recordedAt: query.orderDir === 'asc' ? 'asc' : 'desc' } })).map(r => this.metric(r));
  }
  async saveWeight(userId: string, body: any, id?: string) {
    if (body.user_id && body.user_id !== userId) throw new ForbiddenException();
    if (typeof body.weight !== 'number' || !Number.isFinite(body.weight) || body.weight <= 0 || body.weight >= 1000) throw new BadRequestException('Invalid weight');
    const date = body.recorded_at ? new Date(body.recorded_at) : new Date();
    if (!Number.isFinite(date.getTime()) || date.getTime() > Date.now() + 60000) throw new BadRequestException('Invalid date');
    return this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${userId} FOR UPDATE`;
      const start = new Date(date.toISOString().slice(0, 10)), end = new Date(start.getTime() + 86400000);
      const previous = await tx.physicalMetric.findFirst({ where: { userId, ...(id ? { id } : { recordedAt: { gte: start, lt: end } }) } });
      if (id && !previous) throw new NotFoundException();
      const row = previous ? await tx.physicalMetric.update({ where: { id: previous.id }, data: { weight: body.weight, recordedAt: date, bmi: null, bmr: null, tdee: null } }) : await tx.physicalMetric.create({ data: { userId, weight: body.weight, recordedAt: date } });
      const latest = await tx.physicalMetric.findFirst({ where: { userId }, orderBy: { recordedAt: 'desc' } });
      await tx.profile.update({ where: { userId }, data: { weight: latest.weight } });
      return this.metric(row);
    });
  }
  async removeWeight(userId: string, id: string) {
    return this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${userId} FOR UPDATE`;
      if (!(await tx.physicalMetric.deleteMany({ where: { id, userId } })).count) throw new NotFoundException();
      const latest = await tx.physicalMetric.findFirst({ where: { userId }, orderBy: { recordedAt: 'desc' } });
      if (latest) await tx.profile.update({ where: { userId }, data: { weight: latest.weight } });
      return { id };
    });
  }
}
