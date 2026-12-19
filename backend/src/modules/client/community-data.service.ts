import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'crypto';
import { PrismaService } from '../../prisma/prisma.service';
import { identitySelect } from '../../common/social-access';
const KINDS = new Set(['trainer_channels','trainer_channel_posts','custom_exercises','custom_music','exercise_comments','comment_reactions','app_runtime_controls','app_runtime_controls_audit','in_app_announcements','in_app_announcement_events','professional_bodybuilders']);
@Injectable()
export class CommunityDataService {
  constructor(private prisma: PrismaService) {}
  private row(r: any) { return { ...r.data, id: r.kind === 'app_runtime_controls' ? 'global' : r.id, user_id: r.userId,
    created_at: r.createdAt.toISOString(), updated_at: r.updatedAt.toISOString() }; }
  private require(kind: string) { if (!KINDS.has(kind)) throw new NotFoundException(); }
  private async actor(user: string) { return this.prisma.user.findUniqueOrThrow({ where: { id: user }, select: { id: true, role: true } }); }
  private matches(row: any, q: any) {
    for (const [name, raw] of Object.entries(q)) {
      if (['limit','offset','orderBy','orderDir','_or'].includes(name)) continue;
      const match = name.match(/^(.*)_(gte|lte|gt|lt|in|neq|not_is)$/);
      const field = match?.[1] || name, op = match?.[2] || 'eq', value: any = raw;
      if (!/^[a-zA-Z][a-zA-Z0-9_]*$/.test(field)) throw new BadRequestException();
      const a = row[field];
      if (op === 'eq' && String(a ?? null) !== String(value === 'null' ? null : value)) return false;
      if (op === 'neq' && String(a ?? null) === String(value)) return false;
      if (op === 'not_is' && a == null) return false;
      if (op === 'gte' && !(a >= value) || op === 'lte' && !(a <= value) || op === 'gt' && !(a > value) || op === 'lt' && !(a < value)) return false;
      if (op === 'in') { let values: any; try { values = JSON.parse(value); } catch { throw new BadRequestException(); } if (!Array.isArray(values) || !values.map(String).includes(String(a))) return false; }
    }
    return true;
  }
  async list(kind: string, user: string | null, q: any) {
    this.require(kind);
    const actor = user ? await this.actor(user) : null;
    if (!actor && kind !== 'app_runtime_controls') throw new ForbiddenException();
    if (['app_runtime_controls_audit','in_app_announcement_events'].includes(kind) && actor?.role !== 'ADMIN') throw new ForbiddenException();
    const rows = await this.prisma.clientDocument.findMany({ where: { kind }, orderBy: { createdAt: 'desc' }, take: 5000 });
    const admin = actor?.role === 'ADMIN';
    const relations = user ? await this.prisma.trainerClientRelation.findMany({ where: { athleteId: user, status: 'ACCEPTED' }, select: { trainerId: true } }) : [];
    const accepted = new Set(relations.map(r => r.trainerId));
    const channels = ['trainer_channel_posts','trainer_channels'].includes(kind) ? await this.prisma.clientDocument.findMany({ where: { kind: 'trainer_channels' }, take: 5000 }) : [];
    const posts = kind === 'trainer_channels' ? await this.prisma.clientDocument.findMany({ where: { kind: 'trainer_channel_posts' }, take: 5000 }) : [];
    const now = new Date().toISOString();
    let data = rows.filter(r => {
      const d = r.data as any, owner = r.userId === user;
      if (admin || owner) return true;
      if (kind === 'custom_exercises') return (d.visibility === 'public' && d.approved === true) || (d.shared_with_clients === true && accepted.has(r.userId));
      if (kind === 'custom_music') return d.visibility === 'public';
      if (kind === 'trainer_channels') return d.is_enabled === true;
      if (kind === 'trainer_channel_posts') return d.is_deleted !== true && channels.some(c => c.id === d.channel_id && (c.data as any).is_enabled === true);
      if (kind === 'in_app_announcements') return d.is_active === true && (!d.start_at || d.start_at <= now) && (!d.end_at || d.end_at >= now);
      return ['exercise_comments','comment_reactions','app_runtime_controls','professional_bodybuilders'].includes(kind);
    }).map(r => this.row(r));
    if (kind === 'trainer_channels') data = data.map(r => {
      const visible = posts.filter(p => (p.data as any).channel_id === r.id && (p.data as any).is_deleted !== true);
      return { ...r, post_count: visible.length, last_post_at: visible[0]?.createdAt.toISOString() || null };
    });
    if (kind === 'exercise_comments') {
      const reactions = await this.prisma.clientDocument.findMany({ where: { kind: 'comment_reactions' }, take: 5000 });
      data = data.map(r => ({ ...r, comment_reactions: reactions.filter(x => (x.data as any).comment_id === r.id).map(x => this.row(x)) }));
    }
    if (kind === 'trainer_channel_posts') {
      const users = await this.prisma.user.findMany({ where: { id: { in: [...new Set(data.map(r => r.trainer_id))] } }, select: identitySelect });
      data = data.map(r => { const u = users.find(u => u.id === r.trainer_id); return { ...r, trainer_name: u?.profile?.displayName || u?.username, trainer_username: u?.username, trainer_avatar_url: u?.profile?.avatarUrl }; });
    }
    data = data.filter(r => this.matches(r, q));
    const field = q.orderBy || 'created_at'; data.sort((a,b) => (a[field] === b[field] ? 0 : a[field] < b[field] ? -1 : 1) * (q.orderDir === 'asc' ? 1 : -1));
    const offset = Math.max(0, Number(q.offset) || 0), limit = Math.min(1000, Math.max(1, Number(q.limit) || 200));
    return data.slice(offset, offset + limit);
  }
  async save(kind: string, user: string, body: any, id?: string) {
    this.require(kind);
    if (!body || typeof body !== 'object' || Array.isArray(body) || JSON.stringify(body).length > 128000) throw new BadRequestException();
    const actor = await this.actor(user), admin = actor.role === 'ADMIN';
    const adminOnly = ['app_runtime_controls','in_app_announcements','professional_bodybuilders'].includes(kind);
    if (['app_runtime_controls_audit'].includes(kind)) throw new ForbiddenException('Audit entries are written by the server');
    if (adminOnly && !admin) throw new ForbiddenException();
    if (['trainer_channels','trainer_channel_posts','custom_exercises'].includes(kind) && !['TRAINER','ADMIN'].includes(actor.role)) throw new ForbiddenException();
    for (const field of ['user_id','trainer_id','created_by']) if (body[field] && body[field] !== user && !admin) throw new ForbiddenException();
    return this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${user} FOR UPDATE`;
      if (kind === 'app_runtime_controls') await tx.$queryRaw`SELECT pg_advisory_xact_lock(7401203)`;
      const previous = await tx.clientDocument.findFirst({ where: { kind,
        ...(kind === 'app_runtime_controls' ? { key: 'global' } : kind === 'trainer_channels' && !id ? { userId: user } : id ? { id } : { id: '' }) } });
      if (id && !previous) throw new NotFoundException();
      if (previous && previous.userId !== user && !admin) throw new ForbiddenException();
      const data: any = { ...(previous?.data as any || {}), ...body };
      delete data.id; delete data.user_id; delete data.created_at; delete data.updated_at;
      const owner = previous?.userId || user;
      if (kind === 'trainer_channels') { data.trainer_id = owner; data.is_enabled = data.is_enabled === true; delete data.post_count; delete data.last_post_at; }
      if (kind === 'trainer_channel_posts') {
        const channel = await tx.clientDocument.findFirst({ where: { kind: 'trainer_channels', id: data.channel_id, userId: owner } });
        if (!channel) throw new ForbiddenException();
        if (!previous) {
          const since = new Date(new Date().toISOString().slice(0,10));
          if (await tx.clientDocument.count({ where: { userId: user, kind, createdAt: { gte: since } } }) >= 20) throw new BadRequestException('Daily post limit reached');
        }
        if (!['text','image','video','voice','audio'].includes(data.content_type) ||
            data.text_content != null && (typeof data.text_content !== 'string' || data.text_content.length > 2000) ||
            (data.content_type === 'text' ? !data.text_content?.trim() : typeof data.media_url !== 'string' || !data.media_url)) throw new BadRequestException('Invalid post');
        data.trainer_id = owner; data.is_deleted = data.is_deleted === true;
      }
      if (kind === 'custom_exercises' || kind === 'custom_music') {
        if (typeof data.title !== 'string' || !data.title.trim() || data.title.length > 200 || !['public','private'].includes(data.visibility || 'private')) throw new BadRequestException();
        data.created_by = owner; data.visibility ||= 'private';
        if (kind === 'custom_exercises' && !admin) {
          const wasApproved = (previous?.data as any)?.approved === true;
          data.approved = wasApproved;
          data.is_public = wasApproved ? data.is_public === true : false;
        }
      }
      if (kind === 'exercise_comments') {
        if (typeof data.content !== 'string' || !data.content.trim() || data.content.length > 5000 || data.rating != null && (!Number.isInteger(data.rating) || data.rating < 1 || data.rating > 5)) throw new BadRequestException('Invalid comment');
        const exerciseId = Number(data.exercise_id);
        if (!Number.isInteger(exerciseId) || !await tx.exercise.findUnique({ where: { id: exerciseId } })) throw new BadRequestException('Unknown exercise');
        data.exercise_id = String(exerciseId);
        if (data.parent_id) { const parent = await tx.clientDocument.findFirst({ where: { id: data.parent_id, kind } }); if (!parent || (parent.data as any).exercise_id !== data.exercise_id) throw new BadRequestException('Invalid parent comment'); }
      }
      if (kind === 'comment_reactions') {
        if (!['like','dislike'].includes(data.reaction_type) || !await tx.clientDocument.findFirst({ where: { kind: 'exercise_comments', id: data.comment_id } })) throw new BadRequestException();
      }
      if (kind === 'in_app_announcements') {
        if (typeof data.title !== 'string' || !data.title.trim() || data.title.length > 200) throw new BadRequestException();
        for (const field of ['start_at','end_at']) if (data[field] && !Number.isFinite(Date.parse(data[field]))) throw new BadRequestException();
      }
      if (kind === 'in_app_announcement_events') {
        if (!await tx.clientDocument.findFirst({ where: { id: data.announcement_id, kind: 'in_app_announcements' } })) throw new BadRequestException();
      }
      if (kind === 'app_runtime_controls') {
        const boolKeys = new Set([
          'maintenance_mode', 'force_update', 'ai_hub_enabled', 'academy_enabled',
          'my_club_enabled', 'social_enabled', 'private_chat_enabled',
          'public_chat_enabled', 'ai_chat_enabled',
        ]);
        const strKeys = new Set([
          'maintenance_message', 'min_supported_version', 'latest_version',
          'update_url', 'maintenance_scope', 'ai_chat_unavailable_message', 'updated_by',
        ]);
        const scopes = new Set(['all_non_admin', 'athlete_only', 'trainer_only']);
        const semverRe = /^\d+\.\d+(\.\d+)?([+-][\w.-]+)?$/;
        const parseVer = (v: string) => v.split(/[+-]/)[0].split('.').map(Number);
        const cmpVer = (a: string, b: string) => {
          const pa = parseVer(a), pb = parseVer(b);
          for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
            const diff = (pa[i] || 0) - (pb[i] || 0);
            if (diff !== 0) return diff;
          }
          return 0;
        };
        for (const [k, value] of Object.entries(data)) {
          if (boolKeys.has(k)) {
            if (typeof value !== 'boolean') throw new BadRequestException(`مقدار نامعتبر برای ${k}`);
          } else if (strKeys.has(k)) {
            if (typeof value !== 'string' || value.length > 2000) throw new BadRequestException(`مقدار نامعتبر برای ${k}`);
            const trimmed = value.trim();
            if (k === 'maintenance_scope' && trimmed && !scopes.has(trimmed)) {
              throw new BadRequestException('محدوده نگهداری نامعتبر است');
            }
            if ((k === 'min_supported_version' || k === 'latest_version') && trimmed && !semverRe.test(trimmed)) {
              throw new BadRequestException('فرمت نسخه نامعتبر است (مثال: 1.4.0)');
            }
            if (k === 'update_url' && trimmed) {
              let parsed: URL;
              try { parsed = new URL(trimmed); } catch { throw new BadRequestException('لینک بروزرسانی نامعتبر است'); }
              if (parsed.protocol !== 'https:' || !parsed.hostname) {
                throw new BadRequestException('لینک بروزرسانی باید با https:// شروع شود');
              }
            }
          } else {
            throw new BadRequestException(`فیلد غیرمجاز: ${k}`);
          }
        }
        const minVer = typeof data.min_supported_version === 'string' ? data.min_supported_version.trim() : '';
        const latestVer = typeof data.latest_version === 'string' ? data.latest_version.trim() : '';
        if (minVer && latestVer && cmpVer(minVer, latestVer) > 0) {
          throw new BadRequestException('حداقل نسخه پشتیبانی‌شده نمی‌تواند بزرگ‌تر از آخرین نسخه باشد');
        }
        data.updated_by = user;
      }
      const key = previous?.key || (kind === 'app_runtime_controls' ? 'global' : kind === 'trainer_channels' ? 'channel' : kind === 'comment_reactions' ? data.comment_id : randomUUID());
      const saved = await tx.clientDocument.upsert({ where: { userId_kind_key: { userId: owner, kind, key } },
        create: { userId: owner, kind, key, data }, update: { data } });
      if (kind === 'app_runtime_controls') {
        const prevObj = (previous?.data && typeof previous.data === 'object' ? previous.data : {}) as Record<string, any>;
        const changedKeys = Object.keys(data).filter(k => k !== 'updated_by' && prevObj[k] !== data[k]);
        const summary = changedKeys.length
          ? `بروزرسانی تنظیمات: ${changedKeys.join('، ')}`
          : 'ثبت مجدد تنظیمات دسترسی بدون تغییر فیلد';
        await tx.clientDocument.create({ data: { userId: user, kind: 'app_runtime_controls_audit', key: randomUUID(),
          data: { changed_by: user, changed_at: new Date().toISOString(), change_summary: summary, previous_config: prevObj as any, new_config: data as any } } });
      }
      return this.row(saved);
    });
  }
  async remove(kind: string, user: string, id: string | undefined, q: any) {
    this.require(kind);
    if (['app_runtime_controls','app_runtime_controls_audit'].includes(kind)) throw new ForbiddenException();
    const actor = await this.actor(user);
    const rows = await this.list(kind, user, { ...q, ...(id ? { id } : {}), limit: 1000 });
    if (!id && !q.comment_id) throw new BadRequestException('A record must be selected');
    if (rows.some(r => r.user_id !== user) && actor.role !== 'ADMIN') throw new ForbiddenException();
    await this.prisma.$transaction(async tx => {
      const ids = rows.map(r => r.id);
      if (kind === 'exercise_comments') await tx.clientDocument.deleteMany({ where: { kind: 'comment_reactions', key: { in: ids } } });
      if (kind === 'trainer_channels') await tx.clientDocument.deleteMany({ where: { kind: 'trainer_channel_posts', OR: ids.map(id => ({ data: { path: ['channel_id'], equals: id } })) } });
      await tx.clientDocument.deleteMany({ where: { kind, id: { in: ids } } });
    });
    return rows;
  }
}
