import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { RealtimeService } from '../../common/realtime.module';
import { assertNotBlocked, identityRow, identitySelect, pairKey } from '../../common/social-access';

@Injectable()
export class SocialService {
  constructor(private prisma: PrismaService, private events: RealtimeService) {}
  private pair(a: string, b: string) { return { OR: [{ requesterId: a, addresseeId: b }, { requesterId: b, addresseeId: a }] }; }
  private async target(userId: string, id: string) {
    if (!id || id === userId) throw new BadRequestException('کاربر مقصد معتبر نیست');
    const user = await this.prisma.user.findUnique({ where: { id }, select: { ...identitySelect, isActive: true, isBanned: true, isSystem: true } });
    if (!user || user.isSystem || !user.isActive || user.isBanned) throw new NotFoundException('کاربر یافت نشد');
    return user;
  }
  private async changed(a: string, b: string) {
    for (const id of [a, b]) {
      this.events.user(id, 'social_changed', { changed: true });
      this.events.user(id, 'notification_changed', { refresh: true });
    }
  }
  private requestRow(row: any) {
    return { id: row.id, requester_id: row.requesterId, requested_id: row.addresseeId,
      status: row.status === 'DECLINED' ? 'rejected' : row.status.toLowerCase(), message: row.message,
      created_at: row.createdAt, updated_at: row.updatedAt,
      requester_username: row.requester?.username, requester_full_name: row.requester?.profile?.displayName,
      requester_avatar: row.requester?.profile?.avatarUrl,
      requested_username: row.addressee?.username, requested_full_name: row.addressee?.profile?.displayName,
      requested_avatar: row.addressee?.profile?.avatarUrl };
  }
  async users(userId: string, search?: string) {
    const blocks = await this.prisma.userBlock.findMany({ where: { OR: [{ blockerId: userId }, { blockedId: userId }] } });
    const excluded = new Set([userId, ...blocks.map(b => b.blockerId === userId ? b.blockedId : b.blockerId)]);
    if (!search) {
      const relations = await this.prisma.friendship.findMany({ where: { OR: [{ requesterId: userId }, { addresseeId: userId }], status: { in: ['PENDING', 'ACCEPTED'] } } });
      relations.forEach(r => excluded.add(r.requesterId === userId ? r.addresseeId : r.requesterId));
    } else if (search.trim().length < 3) return [];
    const users = await this.prisma.user.findMany({ where: {
      id: { notIn: [...excluded] }, isActive: true, isBanned: false, isSystem: false,
      profile: { is: { isPublicProfile: true } },
      ...(search ? { username: { startsWith: search.trim().slice(0, 60), mode: 'insensitive' as const } } : {}),
    }, select: identitySelect, orderBy: { createdAt: 'desc' }, take: search ? 12 : 20 });
    return users.map(identityRow);
  }
  async requests(userId: string, direction: string) {
    if (!['received', 'sent'].includes(direction)) throw new BadRequestException();
    const rows = await this.prisma.friendship.findMany({ where: {
      [direction === 'received' ? 'addresseeId' : 'requesterId']: userId, status: 'PENDING',
    }, include: { requester: { select: identitySelect }, addressee: { select: identitySelect } }, orderBy: { createdAt: 'desc' }, take: 200 });
    return rows.map(r => this.requestRow(r));
  }
  async sendRequest(userId: string, targetId: string, message?: string) {
    await this.target(userId, targetId);
    if (message !== undefined && (typeof message !== 'string' || message.length > 500)) throw new BadRequestException('message');
    const row = await this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM users WHERE id IN (${userId}, ${targetId}) ORDER BY id FOR UPDATE`;
      await assertNotBlocked(tx, userId, targetId);
      const existing = await tx.friendship.findFirst({ where: this.pair(userId, targetId) });
      if (existing && ['ACCEPTED', 'PENDING'].includes(existing.status)) return existing;
      const data = { requesterId: userId, addresseeId: targetId, pairKey: pairKey(userId, targetId), status: 'PENDING' as const, message: message || null };
      const saved = existing ? await tx.friendship.update({ where: { id: existing.id }, data }) : await tx.friendship.create({ data });
      await tx.notification.create({ data: { userId: targetId, title: 'درخواست دوستی', body: 'یک درخواست دوستی جدید دریافت کردید', type: 'FRIEND_REQUEST', data: { requester_id: userId, request_id: saved.id } } });
      return saved;
    });
    await this.changed(userId, targetId);
    return this.requestRow(row);
  }
  async respond(userId: string, requestId: string, action: string) {
    if (!['accept', 'reject', 'cancel'].includes(action)) throw new BadRequestException();
    const row = await this.prisma.friendship.findUnique({ where: { id: requestId } });
    if (!row || (action === 'cancel' ? row.requesterId !== userId : row.addresseeId !== userId)) throw new ForbiddenException();
    await this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM users WHERE id IN (${row.requesterId}, ${row.addresseeId}) ORDER BY id FOR UPDATE`;
      await assertNotBlocked(tx, row.requesterId, row.addresseeId);
      const where = { id: row.id, status: 'PENDING' as const };
      if (action === 'cancel') {
        if (!(await tx.friendship.deleteMany({ where })).count) throw new BadRequestException('درخواست در انتظار نیست');
      } else {
        const changed = await tx.friendship.updateMany({ where, data: { status: action === 'accept' ? 'ACCEPTED' : 'DECLINED' } });
        if (!changed.count) {
          const current = await tx.friendship.findUnique({ where: { id: row.id } });
          if (action === 'accept' && current?.status === 'ACCEPTED') return;
          throw new BadRequestException('درخواست در انتظار نیست');
        }
        if (action === 'accept') await tx.notification.create({ data: { userId: row.requesterId, title: 'درخواست پذیرفته شد', body: 'درخواست دوستی شما پذیرفته شد', type: 'FRIEND_ACCEPTED', data: { friend_id: userId } } });
      }
    });
    await this.changed(row.requesterId, row.addresseeId);
    return { success: true };
  }
  async friends(userId: string) {
    const rows = await this.prisma.friendship.findMany({ where: { OR: [{ requesterId: userId }, { addresseeId: userId }], status: 'ACCEPTED' },
      include: { requester: { select: identitySelect }, addressee: { select: identitySelect } }, orderBy: { updatedAt: 'desc' }, take: 1000 });
    return rows.map(r => identityRow(r.requesterId === userId ? r.addressee : r.requester));
  }
  async remove(userId: string, targetId: string) {
    await this.prisma.friendship.deleteMany({ where: { ...this.pair(userId, targetId), status: 'ACCEPTED' } });
    await this.changed(userId, targetId);
    return { success: true };
  }
  async status(userId: string, targetId: string) {
    const blocked = await this.prisma.userBlock.findFirst({ where: { OR: [{ blockerId: userId, blockedId: targetId }, { blockerId: targetId, blockedId: userId }] } });
    if (blocked) return { status: 'blocked' };
    const row = await this.prisma.friendship.findFirst({ where: this.pair(userId, targetId) });
    const status = !row ? 'none' : row.status === 'ACCEPTED' ? 'friends' : row.status === 'DECLINED' ? (row.requesterId === userId ? 'requestRejected' : 'none') : row.requesterId === userId ? 'requestSent' : 'requestReceived';
    return { status, request_id: row?.status === 'PENDING' ? row.id : null };
  }
  async block(userId: string, targetId: string) {
    await this.target(userId, targetId);
    await this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM users WHERE id IN (${userId}, ${targetId}) ORDER BY id FOR UPDATE`;
      await tx.userBlock.upsert({ where: { blockerId_blockedId: { blockerId: userId, blockedId: targetId } }, create: { blockerId: userId, blockedId: targetId }, update: {} });
      await tx.friendship.deleteMany({ where: this.pair(userId, targetId) });
    });
    await this.changed(userId, targetId);
    return { success: true };
  }
  async unblock(userId: string, targetId: string) {
    await this.prisma.userBlock.deleteMany({ where: { blockerId: userId, blockedId: targetId } });
    await this.changed(userId, targetId);
    return { success: true };
  }
  async blocked(userId: string) {
    const rows = await this.prisma.userBlock.findMany({ where: { blockerId: userId }, include: { blocked: { select: identitySelect } }, orderBy: { createdAt: 'desc' } });
    return rows.map(r => identityRow(r.blocked));
  }
  async profileStats(viewer: string, target: string) {
    const user = await this.prisma.user.findFirst({ where: { isActive: true, isBanned: false, OR: [{ id: target }, { profile: { id: target } }] }, include: { profile: true } });
    if (!user || user.id !== viewer && !user.profile?.isPublicProfile) throw new NotFoundException();
    const [workouts, meals, trainers, friends] = await Promise.all([
      this.prisma.workoutProgram.findMany({ where: { athleteId: user.id }, select: { isActive: true, isExpired: true, clientDocument: true } }),
      this.prisma.mealPlan.findMany({ where: { athleteId: user.id }, select: { isActive: true, clientDocument: true } }),
      this.prisma.trainerClientRelation.count({ where: { athleteId: user.id, status: 'ACCEPTED' } }),
      this.prisma.friendship.count({ where: { status: 'ACCEPTED', OR: [{ requesterId: user.id }, { addresseeId: user.id }] } }),
    ]);
    const programs = [...workouts, ...meals].filter(r => (r.clientDocument as any)?.is_deleted !== true);
    return { active_programs: programs.filter(r => r.isActive && !(r as any).isExpired).length, total_programs: programs.length, active_trainers: trainers, friends };
  }
  async stats(userId: string) {
    const [friends, received, sent] = await Promise.all([
      this.prisma.friendship.count({ where: { OR: [{ requesterId: userId }, { addresseeId: userId }], status: 'ACCEPTED' } }),
      this.prisma.friendship.count({ where: { addresseeId: userId, status: 'PENDING' } }),
      this.prisma.friendship.count({ where: { requesterId: userId, status: 'PENDING' } }),
    ]);
    return { friends_count: friends, received_requests_count: received, sent_requests_count: sent };
  }
}
