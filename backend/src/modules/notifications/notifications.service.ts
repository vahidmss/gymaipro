import { BadRequestException, ForbiddenException, Injectable, Optional } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { RealtimeService } from '../../common/realtime.module';
import { FcmPushService } from './fcm-push.service';
@Injectable()
export class NotificationsService {
  constructor(
    private prisma: PrismaService,
    private events: RealtimeService,
    @Optional() private fcm?: FcmPushService,
  ) {}
  private row(r: any) {
    const type = r.type.toLowerCase();
    return { ...r, user_id: r.userId, message: r.body, is_read: r.isRead, created_at: r.createdAt,
      type: type === 'chat' || type.startsWith('friend') ? 'message' : type,
      priority: r.data?.priority || 1, action_url: r.data?.action_url || null };
  }
  async getNotifications(userId: string, query: any = {}) {
    const limit = Math.min(100, Math.max(1, Number(query.limit) || 50));
    const offset = Math.max(0, Number(query.offset) || 0);
    const type = query.type?.toUpperCase();
    const where: any = { userId,
      ...(query.is_read != null ? { isRead: query.is_read === 'true' } : {}),
      ...(type ? { type: type === 'MESSAGE' ? { in: ['CHAT', 'FRIEND_REQUEST', 'FRIEND_ACCEPTED', 'MESSAGE'] } : type } : {}),
      ...(query.search ? { OR: [{ title: { contains: String(query.search).slice(0, 200), mode: 'insensitive' } }, { body: { contains: String(query.search).slice(0, 200), mode: 'insensitive' } }] } : {}) };
    return (await this.prisma.notification.findMany({ where, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], take: Math.floor(limit), skip: Math.floor(offset) })).map(r => this.row(r));
  }
  private changed(userId: string) { this.events.user(userId, 'notification_changed', { refresh: true }); }
  async unread(userId: string) { return this.prisma.notification.count({ where: { userId, isRead: false } }); }
  async markAsRead(id: string, userId: string) {
    const result = await this.prisma.notification.updateMany({ where: { id, userId }, data: { isRead: true } });
    this.changed(userId); return result.count > 0;
  }
  async markAllAsRead(userId: string) {
    const result = await this.prisma.notification.updateMany({ where: { userId, isRead: false }, data: { isRead: true } });
    this.changed(userId); return result.count;
  }
  async remove(userId: string, id?: string) {
    const result = await this.prisma.notification.deleteMany({ where: { userId, ...(id ? { id } : { isRead: true }) } });
    this.changed(userId); return id ? result.count > 0 : result.count;
  }
  async create(userId: string, body: any) {
    if (body.user_id && body.user_id !== userId) throw new ForbiddenException();
    if (typeof body.title !== 'string' || !body.title.trim() || body.title.length > 200 ||
        typeof body.message !== 'string' || body.message.length > 2000 ||
        !['welcome', 'reminder', 'system'].includes(body.type)) throw new BadRequestException();
    const row = await this.prisma.notification.create({ data: { userId, title: body.title, body: body.message,
      type: body.type.toUpperCase(), data: { ...(body.data || {}), priority: Math.min(5, Math.max(1, Number(body.priority) || 1)), action_url: body.action_url || null } } });
    this.changed(userId);
    if (this.fcm?.isConfigured()) {
      void this.fcm.sendToUser(userId, { title: body.title, body: body.message, data: { notification_id: row.id, type: body.type } }).catch(() => {});
    }
    return this.row(row);
  }
}
