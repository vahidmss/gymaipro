import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { identityRow, identitySelect, assertNotBlocked } from '../../common/social-access';
import { RealtimeService } from '../../common/realtime.module';
const statuses = {
  pending: 'PENDING',
  active: 'ACCEPTED',
  accepted: 'ACCEPTED',
  rejected: 'REJECTED',
  ended: 'TERMINATED',
  inactive: 'TERMINATED',
  blocked: 'TERMINATED',
} as const;
const clientIdentitySelect = {
  id: true,
  username: true,
  role: true,
  profile: {
    select: {
      firstName: true,
      lastName: true,
      displayName: true,
      avatarUrl: true,
      height: true,
      weight: true,
      fitnessGoal: true,
      bio: true,
      streakDays: true,
      lastActivityDate: true,
      league: true,
    },
  },
} as const;
@Injectable()
export class TrainerDataService {
  constructor(private prisma: PrismaService, private events: RealtimeService) {}
  private async trainer(user: string) {
    const actor = await this.prisma.user.findUnique({ where: { id: user } });
    if (!actor || !['TRAINER', 'ADMIN'].includes(actor.role) || actor.isSystem) throw new ForbiddenException();
    return actor;
  }
  private clientRow(user: any, includeMetrics: boolean) {
    const base = identityRow(user);
    if (!includeMetrics) return base;
    return {
      ...base,
      height: user.profile?.height ?? null,
      weight: user.profile?.weight ?? null,
      fitness_goals: user.profile?.fitnessGoal ? [user.profile.fitnessGoal] : [],
      fitness_goal: user.profile?.fitnessGoal ?? null,
      bio: user.profile?.bio ?? null,
      streak_days: user.profile?.streakDays ?? 0,
      last_activity_date: user.profile?.lastActivityDate ?? null,
      league: user.profile?.league ?? null,
    };
  }
  private relation(r: any, viewerId?: string) {
    const isTrainerViewer = viewerId === r.trainerId;
    return {
      id: r.id,
      trainer_id: r.trainerId,
      client_id: r.athleteId,
      status: r.status === 'ACCEPTED' ? 'active' : r.status === 'TERMINATED' ? 'ended' : r.status.toLowerCase(),
      start_date: r.startDate,
      end_date: r.endDate,
      notes: r.notes,
      created_at: r.createdAt,
      updated_at: r.updatedAt,
      ...(r.athlete ? { client: this.clientRow(r.athlete, isTrainerViewer) } : {}),
      ...(r.trainer ? { trainer: identityRow(r.trainer) } : {}),
    };
  }
  private page(rows: any[], q: any) { return rows.slice(Math.max(0, Number(q.offset) || 0), Math.max(0, Number(q.offset) || 0) + Math.min(1000, Math.max(1, Number(q.limit) || 200))); }
  async relations(user: string, q: any) {
    if (q.status && !statuses[q.status]) throw new BadRequestException();
    const rows = await this.prisma.trainerClientRelation.findMany({ where: {
      AND: [{ OR: [{ trainerId: user }, { athleteId: user }] },
        ...(q.id ? [{ id: q.id }] : []), ...(q.trainer_id ? [{ trainerId: q.trainer_id }] : []),
        ...(q.client_id ? [{ athleteId: q.client_id }] : []), ...(q.status ? [{ status: statuses[q.status] }] : [])],
    }, include: { athlete: { select: clientIdentitySelect }, trainer: { select: identitySelect } }, orderBy: { updatedAt: 'desc' }, take: 1000 });
    return this.page(rows.map(r => this.relation(r, user)), q);
  }
  async request(user: string, body: any) {
    const requestedTrainerId = String(body.trainer_id || '').trim();
    const requestedClientId = String(body.client_id || '').trim();
    const isTrainerAddingClient = Boolean(
      requestedTrainerId && requestedTrainerId === user && requestedClientId && requestedClientId !== user,
    );

    if (isTrainerAddingClient) {
      await this.trainer(user);
      const athlete = await this.prisma.user.findUnique({ where: { id: requestedClientId } });
      if (!athlete || athlete.isSystem || !athlete.isActive || athlete.isBanned) {
        throw new BadRequestException('ورزشکار معتبر یافت نشد');
      }
      const desiredStatus = body.status === 'pending' ? 'PENDING' : 'ACCEPTED';
      const row = await this.prisma.$transaction(async tx => {
        await tx.$queryRawUnsafe('SELECT id FROM users WHERE id IN ($1,$2) ORDER BY id FOR UPDATE', user, athlete.id);
        await assertNotBlocked(tx, user, athlete.id);
        const saved = await tx.trainerClientRelation.upsert({
          where: { trainerId_athleteId: { trainerId: user, athleteId: athlete.id } },
          create: {
            trainerId: user,
            athleteId: athlete.id,
            status: desiredStatus,
            startDate: desiredStatus === 'ACCEPTED' ? new Date() : null,
            notes: typeof body.notes === 'string' ? body.notes.slice(0, 2000) : null,
          },
          update: {
            status: desiredStatus,
            startDate: desiredStatus === 'ACCEPTED' ? new Date() : null,
            endDate: null,
            ...(typeof body.notes === 'string' ? { notes: body.notes.slice(0, 2000) } : {}),
          },
          include: { athlete: { select: clientIdentitySelect }, trainer: { select: identitySelect } },
        });
        const count = await tx.trainerClientRelation.count({ where: { trainerId: user, status: 'ACCEPTED' } });
        await tx.trainerDetail.updateMany({ where: { userId: user }, data: { activeClientsCount: count } });
        return saved;
      });
      for (const actor of [user, athlete.id]) this.events.user(actor, 'trainer_changed', { refresh: true });
      return this.relation(row, user);
    }

    if (body.client_id && body.client_id !== user || body.status && body.status !== 'pending') throw new ForbiddenException();
    if (body.trainer_id === user) throw new BadRequestException();
    const target = await this.prisma.user.findUnique({ where: { id: body.trainer_id || '' } });
    if (!target || target.role !== 'TRAINER' || target.isSystem || !target.isActive || target.isBanned) throw new BadRequestException('Invalid trainer');
    const row = await this.prisma.$transaction(async tx => {
      await tx.$queryRawUnsafe('SELECT id FROM users WHERE id IN ($1,$2) ORDER BY id FOR UPDATE', user, target.id);
      await assertNotBlocked(tx, user, target.id);
      const previous = await tx.trainerClientRelation.findUnique({ where: { trainerId_athleteId: { trainerId: target.id, athleteId: user } } });
      if (previous && ['PENDING','ACCEPTED'].includes(previous.status)) return previous;
      return tx.trainerClientRelation.upsert({ where: { trainerId_athleteId: { trainerId: target.id, athleteId: user } },
        create: { trainerId: target.id, athleteId: user }, update: { status: 'PENDING', startDate: null, endDate: null } });
    });
    this.events.user(target.id, 'trainer_changed', { refresh: true });
    return this.relation(row, user);
  }
  async updateRelation(user: string, id: string | undefined, body: any, q: any) {
    if (!statuses[body.status]) throw new BadRequestException('Invalid status');
    const row = await this.prisma.trainerClientRelation.findFirst({ where: {
      ...(id ? { id } : q.trainer_id && q.client_id ? { trainerId: q.trainer_id, athleteId: q.client_id } : { id: '' }),
      OR: [{ trainerId: user }, { athleteId: user }],
    } });
    if (!row) throw new NotFoundException();
    const rawStatus = String(body.status);
    const status = statuses[rawStatus];
    if (status === 'PENDING' || row.trainerId !== user && status !== 'TERMINATED') throw new ForbiddenException();
    const updated = await this.prisma.$transaction(async tx => {
      await tx.$queryRawUnsafe('SELECT id FROM users WHERE id IN ($1,$2) ORDER BY id FOR UPDATE', row.trainerId, row.athleteId);
      const current = await tx.trainerClientRelation.findUniqueOrThrow({ where: { id: row.id } });
      const canReactivate =
        row.trainerId === user &&
        status === 'ACCEPTED' &&
        (current.status === 'TERMINATED' || current.status === 'REJECTED');
      if (status !== current.status && status !== 'TERMINATED' && current.status !== 'PENDING' && !canReactivate) {
        throw new BadRequestException('Request is no longer pending');
      }
      if (rawStatus === 'blocked' && row.trainerId === user) {
        await tx.userBlock.upsert({
          where: { blockerId_blockedId: { blockerId: row.trainerId, blockedId: row.athleteId } },
          create: { blockerId: row.trainerId, blockedId: row.athleteId },
          update: {},
        });
      } else if (status === 'ACCEPTED' && row.trainerId === user) {
        await tx.userBlock.deleteMany({ where: { blockerId: row.trainerId, blockedId: row.athleteId } });
        await assertNotBlocked(tx, row.trainerId, row.athleteId);
      }
      const saved = await tx.trainerClientRelation.update({
        where: { id: row.id },
        data: {
          status,
          ...(typeof body.notes === 'string' ? { notes: body.notes.slice(0, 2000) } : {}),
          ...(status === 'ACCEPTED' ? { startDate: current.startDate || new Date(), endDate: null } : status === 'TERMINATED' ? { endDate: new Date() } : {}),
        },
        include: { athlete: { select: clientIdentitySelect }, trainer: { select: identitySelect } },
      });
      const count = await tx.trainerClientRelation.count({ where: { trainerId: row.trainerId, status: 'ACCEPTED' } });
      await tx.trainerDetail.updateMany({ where: { userId: row.trainerId }, data: { activeClientsCount: count } });
      return saved;
    });
    for (const actor of [row.trainerId, row.athleteId]) this.events.user(actor, 'trainer_changed', { refresh: true });
    return this.relation(updated, user);
  }
  async deleteRelation(user: string, id: string, q: any) {
    const rows = await this.relations(user, { ...q, ...(id ? { id } : {}) });
    if (rows.length !== 1) throw new BadRequestException('One relationship must be selected');
    // Ending retains the historical consent needed by reviews and past programs.
    return this.updateRelation(user, rows[0].id, { status: 'ended' }, {});
  }
  private detail(row: any, extra: any = {}) {
    return { ...extra, id: row.userId, specialties: row.specializations ? row.specializations.split(',').map(x => x.trim()) : [],
      experience_years: row.experienceYears, hourly_rate: row.monthlyFee, bio_extended: row.bio, is_verified: row.isVerified,
      reviews_count: row.reviewsCount, rating: row.reviewsCount ? row.score : 0, active_clients_count: row.activeClientsCount,
      created_at: row.createdAt, updated_at: row.updatedAt };
  }
  async details(user: string, q: any) {
    const rows = await this.prisma.trainerDetail.findMany({ where: { ...(q.id ? { userId: q.id } : {}), user: { isActive: true, isBanned: false } }, take: 1000 });
    const extra = await this.prisma.clientDocument.findMany({ where: { kind: 'trainer_profile_details', userId: { in: rows.map(r => r.userId) } } });
    return this.page(rows.map(r => this.detail(r, extra.find(e => e.userId === r.userId)?.data)), q);
  }
  async saveDetail(user: string, body: any, id?: string) {
    await this.trainer(user);
    if ((id && id !== user) || (body.id && body.id !== user)) throw new ForbiddenException();
    if (body.experience_years != null && (!Number.isInteger(body.experience_years) || body.experience_years < 0 || body.experience_years > 80) ||
        body.hourly_rate != null && (!Number.isSafeInteger(body.hourly_rate) || body.hourly_rate < 0 || body.hourly_rate > 100000000) ||
        body.specialties != null && (!Array.isArray(body.specialties) || body.specialties.length > 30 || body.specialties.some(x => typeof x !== 'string' || x.length > 100)) ||
        body.bio_extended != null && (typeof body.bio_extended !== 'string' || body.bio_extended.length > 10000)) throw new BadRequestException();
    return this.prisma.$transaction(async tx => {
      const data: any = { ...(body.experience_years != null ? { experienceYears: body.experience_years } : {}),
        ...(body.hourly_rate != null ? { monthlyFee: body.hourly_rate } : {}), ...(body.specialties ? { specializations: body.specialties.join(', ') } : {}),
        ...(body.bio_extended != null ? { bio: body.bio_extended } : {}) };
      const row = await tx.trainerDetail.upsert({ where: { userId: user }, create: { userId: user, ...data }, update: data });
      const old = await tx.clientDocument.findUnique({ where: { userId_kind_key: { userId: user, kind: 'trainer_profile_details', key: 'profile' } } });
      const extra: any = { ...(old?.data as any || {}) };
      for (const k of ['certifications','education','availability']) if (body[k] !== undefined) extra[k] = body[k];
      if (JSON.stringify(extra).length > 20000) throw new BadRequestException();
      await tx.clientDocument.upsert({ where: { userId_kind_key: { userId: user, kind: 'trainer_profile_details', key: 'profile' } }, create: { userId: user, kind: 'trainer_profile_details', key: 'profile', data: extra }, update: { data: extra } });
      return this.detail(row, extra);
    });
  }
  private review(row: any) { return { id: row.id, trainer_id: row.trainerDetail.userId, client_id: row.athleteId, rating: row.rating,
    review: row.comment, created_at: row.createdAt, updated_at: row.createdAt, client: row.athlete ? identityRow(row.athlete) : null }; }
  async reviews(user: string, q: any) {
    const rows = await this.prisma.trainerReview.findMany({ where: {
      ...(q.id ? { id: q.id } : {}), ...(q.trainer_id ? { trainerDetail: { userId: q.trainer_id } } : {}), ...(q.client_id ? { athleteId: q.client_id } : {}),
    }, include: { trainerDetail: { select: { userId: true } }, athlete: { select: identitySelect } }, orderBy: { createdAt: 'desc' }, take: 1000 });
    return this.page(rows.map(r => this.review(r)), q);
  }
  async saveReview(user: string, body: any, id?: string, q: any = {}) {
    const trainerId = body.trainer_id || q.trainer_id;
    if (body.client_id && body.client_id !== user || !Number.isInteger(body.rating) || body.rating < 1 || body.rating > 5 || (body.review != null && (typeof body.review !== 'string' || body.review.length > 5000))) throw new BadRequestException();
    return this.prisma.$transaction(async tx => {
      await tx.$queryRawUnsafe('SELECT id FROM users WHERE id IN ($1,$2) ORDER BY id FOR UPDATE', user, trainerId || user);
      const detail = await tx.trainerDetail.findUnique({ where: { userId: trainerId || '' } });
      if (!detail || !await tx.trainerClientRelation.findFirst({ where: { trainerId, athleteId: user, status: { in: ['ACCEPTED','TERMINATED'] } } })) throw new ForbiddenException();
      const old = await tx.trainerReview.findFirst({ where: { trainerDetailId: detail.id, athleteId: user, ...(id ? { id } : {}) } });
      if (id && !old) throw new NotFoundException();
      const saved = old ? await tx.trainerReview.update({ where: { id: old.id }, data: { rating: body.rating, comment: body.review }, include: { trainerDetail: { select: { userId: true } } } }) : await tx.trainerReview.create({ data: { trainerDetailId: detail.id, athleteId: user, rating: body.rating, comment: body.review }, include: { trainerDetail: { select: { userId: true } } } });
      const stats = await tx.trainerReview.aggregate({ where: { trainerDetailId: detail.id }, _avg: { rating: true }, _count: true });
      await tx.trainerDetail.update({ where: { id: detail.id }, data: { score: stats._avg.rating || 0, reviewsCount: stats._count } });
      return this.review(saved);
    });
  }
  async deleteReview(user: string, id: string | undefined, q: any) {
    const actor = await this.prisma.user.findUniqueOrThrow({ where: { id: user } });
    const row = await this.prisma.trainerReview.findFirst({ where: id ? { id } : q.trainer_id ? { athleteId: user, trainerDetail: { userId: q.trainer_id } } : { id: '' }, include: { trainerDetail: true } });
    if (!row) throw new NotFoundException();
    if (row.athleteId !== user && actor.role !== 'ADMIN') throw new ForbiddenException();
    await this.prisma.$transaction(async tx => {
      await tx.$queryRawUnsafe('SELECT id FROM users WHERE id IN ($1,$2) ORDER BY id FOR UPDATE', row.athleteId, row.trainerDetail.userId);
      await tx.trainerReview.delete({ where: { id: row.id } });
      const stats = await tx.trainerReview.aggregate({ where: { trainerDetailId: row.trainerDetailId }, _avg: { rating: true }, _count: true });
      await tx.trainerDetail.update({ where: { id: row.trainerDetailId }, data: { score: stats._avg.rating || 0, reviewsCount: stats._count } });
    });
    return { id: row.id };
  }
  private certificate(row: any, extra: any = {}) {
    return { ...extra, id: row.id, trainer_id: row.trainerDetail.userId, title: row.title,
      type: extra.type || 'other', description: extra.description || '', issuing_organization: row.organization,
      certificate_url: row.fileUrl, certificate_images: [row.fileUrl], status: row.isApproved ? 'approved' : extra.review_status || 'pending',
      created_at: row.createdAt, updated_at: extra.reviewed_at || row.createdAt,
      ...(row.trainerDetail.user ? { trainer: identityRow(row.trainerDetail.user) } : {}) };
  }
  async certificates(user: string, q: any) {
    const actor = await this.prisma.user.findUniqueOrThrow({ where: { id: user } });
    const rows = await this.prisma.trainerCertificate.findMany({ where: {
      ...(q.id ? { id: q.id } : {}), ...(q.trainer_id ? { trainerDetail: { userId: q.trainer_id } } : {}),
      ...(actor.role !== 'ADMIN' ? { OR: [{ isApproved: true }, { trainerDetail: { userId: user } }] } : {}),
    }, include: { trainerDetail: { select: { userId: true, user: { select: identitySelect } } } }, orderBy: { createdAt: 'desc' }, take: 1000 });
    const meta = await this.prisma.clientDocument.findMany({ where: { kind: 'certificate_metadata', key: { in: rows.map(r => r.id) } } });
    const data = rows.map(r => this.certificate(r, meta.find(m => m.key === r.id)?.data));
    return this.page(data.filter(r => (!q.status || q.status === r.status) && (!q.type || q.type === r.type)), q);
  }
  async activities(user: string) {
    await this.trainer(user);
    const [workouts, meals] = await Promise.all([
      this.prisma.workoutProgram.findMany({ where: { trainerId: user }, include: { athlete: { select: identitySelect } }, take: 1000 }),
      this.prisma.mealPlan.findMany({ where: { trainerId: user }, include: { athlete: { select: identitySelect } }, take: 1000 }),
    ]);
    const adapt = (row: any, service: string) => ({ ...identityRow(row.athlete), id: row.id, user_id: row.athleteId, trainer_id: user,
      // Keep the program ID separate from the athlete's public identity ID.
      program_id: row.id, service_type: service, status: row.isActive ? 'active' : 'inactive', program_status: 'completed',
      program_registration_date: row.clientDocument?.sent_at || null, expiry_date: row.clientDocument?.expiry_date || row.endDate?.toISOString() || null,
      final_amount: null, purchase_date: null, avatar_url: row.athlete.profile?.avatarUrl || null });
    return [...workouts.filter(r => (r.clientDocument as any)?.sent_at && (r.clientDocument as any)?.is_deleted !== true).map(r => adapt(r, 'training')),
      ...meals.filter(r => (r.clientDocument as any)?.sent_at && (r.clientDocument as any)?.is_deleted !== true).map(r => adapt(r, 'diet'))]
      .sort((a, b) => String(b.program_registration_date).localeCompare(String(a.program_registration_date)));
  }
  async certificateStats(user: string, q: any) {
    const rows = await this.certificates(user, { trainer_id: q.trainer_id, limit: 1000 });
    const approved = rows.filter(r => r.status === 'approved').length;
    const rejected = rows.filter(r => r.status === 'rejected').length;
    const pending = rows.filter(r => r.status === 'pending').length;
    return [{ total_certificates: rows.length, approved_certificates: approved, pending_certificates: pending, rejected_certificates: rejected,
      total: rows.length, approved, rejected, pending, approved_count: approved, pending_count: pending, rejected_count: rejected }];
  }
  async saveCertificate(user: string, body: any, id?: string) {
    const actor = await this.prisma.user.findUniqueOrThrow({ where: { id: user } });
    if (id) {
      if (actor.role !== 'ADMIN' || !['approved', 'rejected', 'pending'].includes(body.status)) throw new ForbiddenException();
      const old = await this.prisma.trainerCertificate.findUnique({ where: { id }, include: { trainerDetail: true } });
      if (!old) throw new NotFoundException();
      return this.prisma.$transaction(async tx => {
        await tx.$queryRaw`SELECT id FROM users WHERE id = ${old.trainerDetail.userId} FOR UPDATE`;
        const saved = await tx.trainerCertificate.update({ where: { id }, data: { isApproved: body.status === 'approved' }, include: { trainerDetail: { select: { userId: true } } } });
        const previous = await tx.clientDocument.findUnique({ where: { userId_kind_key: { userId: old.trainerDetail.userId, kind: 'certificate_metadata', key: id } } });
        const nowIso = new Date().toISOString();
        const isApproved = body.status === 'approved';
        const data: any = {
          ...(previous?.data as any || {}),
          review_status: body.status,
          rejection_reason: isApproved ? '' : String(body.rejection_reason || '').slice(0, 1000),
          approved_by: isApproved ? user : null,
          approved_at: isApproved ? nowIso : null,
          rejected_by: body.status === 'rejected' ? user : null,
          rejected_at: body.status === 'rejected' ? nowIso : null,
        };
        await tx.clientDocument.upsert({ where: { userId_kind_key: { userId: old.trainerDetail.userId, kind: 'certificate_metadata', key: id } }, create: { userId: old.trainerDetail.userId, kind: 'certificate_metadata', key: id, data }, update: { data } });
        const count = await tx.trainerCertificate.count({ where: { trainerDetailId: old.trainerDetailId, isApproved: true } });
        await tx.trainerDetail.update({ where: { id: old.trainerDetailId }, data: { isVerified: count > 0 } });
        return this.certificate(saved, data);
      });
    }
    await this.trainer(user);
    if (body.trainer_id && body.trainer_id !== user || body.status && body.status !== 'pending') throw new ForbiddenException();
    const url = body.certificate_url || body.fileUrl;
    if (typeof body.title !== 'string' || !body.title.trim() || body.title.length > 200 || typeof url !== 'string' || url.length > 2000) throw new BadRequestException();
    const stored = await this.prisma.storedFile.findMany({ where: { userId: user, bucket: { in: ['certificates', 'coach_certificates'] } } });
    let pathname: string; try { pathname = decodeURIComponent(new URL(url, 'http://local').pathname); } catch { throw new BadRequestException(); }
    if (!stored.some(f => pathname.endsWith(`/storage/${f.bucket}/${f.logicalPath}`))) throw new ForbiddenException('An owned uploaded certificate is required');
    return this.prisma.$transaction(async tx => {
      const detail = await tx.trainerDetail.upsert({ where: { userId: user }, create: { userId: user }, update: {} });
      const row = await tx.trainerCertificate.create({ data: { trainerDetailId: detail.id, title: body.title,
        organization: body.issuing_organization || null, issuedYear: body.issuedYear || body.issued_year || null, fileUrl: url }, include: { trainerDetail: { select: { userId: true } } } });
      const data: any = { type: String(body.type || 'other').slice(0, 80), description: String(body.description || '').slice(0, 5000), review_status: 'pending' };
      await tx.clientDocument.create({ data: { userId: user, kind: 'certificate_metadata', key: row.id, data } });
      return this.certificate(row, data);
    });
  }
  async deleteCertificate(user: string, id: string) {
    const actor = await this.prisma.user.findUniqueOrThrow({ where: { id: user } });
    const row = await this.prisma.trainerCertificate.findUnique({ where: { id }, include: { trainerDetail: true } });
    if (!row) throw new NotFoundException();
    if (actor.role !== 'ADMIN' && (row.trainerDetail.userId !== user || row.isApproved)) throw new ForbiddenException();
    await this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${row.trainerDetail.userId} FOR UPDATE`;
      const current = await tx.trainerCertificate.findUniqueOrThrow({ where: { id } });
      if (actor.role !== 'ADMIN' && current.isApproved) throw new ForbiddenException();
      await tx.trainerCertificate.delete({ where: { id } });
      await tx.clientDocument.deleteMany({ where: { kind: 'certificate_metadata', key: id } });
      const count = await tx.trainerCertificate.count({ where: { trainerDetailId: row.trainerDetailId, isApproved: true } });
      await tx.trainerDetail.update({ where: { id: row.trainerDetailId }, data: { isVerified: count > 0 } });
    });
    return true;
  }

}
