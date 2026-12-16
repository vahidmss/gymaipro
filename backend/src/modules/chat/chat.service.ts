import { BadRequestException, ForbiddenException, Injectable, NotFoundException, Optional } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { RealtimeService } from '../../common/realtime.module';
import { assertNotBlocked, identitySelect, pairKey } from '../../common/social-access';

export const PUBLIC_CHAT_ID = '00000000-0000-4000-8000-000000000002';
const senderInclude = { sender: { select: identitySelect } };

@Injectable()
export class ChatService {
  constructor(private prisma: PrismaService, @Optional() private events?: RealtimeService) {}

  async assertCanAccessConversation(userId: string, conversationId: string) {
    if (!userId || !conversationId) throw new ForbiddenException();
    const row = await this.prisma.chatConversation.findUnique({ where: { id: conversationId } });
    if (!row || (row.type !== 'PUBLIC' && row.participant1Id !== userId && row.participant2Id !== userId)) throw new ForbiddenException('Conversation access denied');
    return row;
  }
  async publicConversation() {
    return this.prisma.chatConversation.upsert({ where: { id: PUBLIC_CHAT_ID },
      create: { id: PUBLIC_CHAT_ID, type: 'PUBLIC' }, update: {} });
  }
  private state(userId: string, conversationId: string) {
    return this.prisma.chatParticipantState.findUnique({ where: { conversationId_userId: { conversationId, userId } } });
  }
  private messageRow(row: any, conversation: any, revealDeleted = false) {
    const p = row.sender?.profile;
    const hide = row.isDeleted && !revealDeleted;
    return { ...row, conversation_id: row.conversationId, sender_id: row.senderId,
      receiver_id: conversation.type === 'PUBLIC' ? '' : (row.senderId === conversation.participant1Id ? conversation.participant2Id : conversation.participant1Id),
      message: hide ? '' : row.text || '', text: hide ? '' : row.text || '',
      message_type: row.messageType, is_read: row.isRead, is_deleted: row.isDeleted,
      mediaUrl: hide ? null : row.mediaUrl, attachment_url: hide ? null : row.mediaUrl, attachment_type: row.mediaType,
      attachment_name: row.attachmentName, attachment_size: row.attachmentSize, duration_seconds: row.durationSeconds,
      created_at: row.createdAt, updated_at: row.updatedAt,
      sender_name: p?.displayName || row.sender?.username || 'User',
      sender_username: row.sender?.username, sender_first_name: p?.firstName, sender_last_name: p?.lastName,
      sender_avatar: p?.avatarUrl, sender_avatar_url: p?.avatarUrl, sender_role: row.sender?.role?.toLowerCase(),
      is_public: conversation.type === 'PUBLIC' };
  }
  private async conversationRow(conv: any, viewerId: string) {
    const ids = [conv.participant1Id, conv.participant2Id].filter(Boolean);
    const users = await this.prisma.user.findMany({ where: { id: { in: ids } }, select: identitySelect });
    const a = users.find(u => u.id === conv.participant1Id), b = users.find(u => u.id === conv.participant2Id);
    const states = await this.prisma.chatParticipantState.findMany({ where: { conversationId: conv.id } });
    const unread = async (id: string) => {
      const s = states.find(s => s.userId === id);
      return this.prisma.chatMessage.count({ where: { conversationId: conv.id, senderId: { not: id }, isDeleted: false, isRead: false,
        ...(s?.clearedAt ? { createdAt: { gt: s.clearedAt } } : {}) } });
    };
    const [u1, u2] = await Promise.all([unread(conv.participant1Id), unread(conv.participant2Id)]);
    const latest = await this.prisma.chatMessage.findFirst({ where: { conversationId: conv.id, isDeleted: false }, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }] });
    return { ...conv, user1_id: conv.participant1Id, user2_id: conv.participant2Id,
      user1_name: a?.profile?.displayName || a?.username, user2_name: b?.profile?.displayName || b?.username,
      user1_avatar: a?.profile?.avatarUrl, user2_avatar: b?.profile?.avatarUrl,
      last_message: latest?.text || (latest?.mediaUrl ? 'Media' : null), last_message_at: latest?.createdAt || null,
      last_message_sender_id: latest?.senderId, user1_unread_count: u1, user2_unread_count: u2,
      user1_last_read_at: states.find(s => s.userId === conv.participant1Id)?.lastReadAt,
      user2_last_read_at: states.find(s => s.userId === conv.participant2Id)?.lastReadAt,
      otherUser: viewerId === conv.participant1Id ? b : a, unreadCount: viewerId === conv.participant1Id ? u1 : u2,
      created_at: conv.createdAt, updated_at: conv.updatedAt };
  }
  private async publishConversation(conv: any) {
    if (conv.type === 'PUBLIC') return;
    for (const id of [conv.participant1Id, conv.participant2Id]) {
      if (id) this.events?.user(id, 'conversation_changed', await this.conversationRow(conv, id));
    }
  }
  async getOrCreateDirectConversation(userId: string, targetId: string) {
    if (!targetId || userId === targetId) throw new BadRequestException('Invalid target');
    const target = await this.prisma.user.findUnique({ where: { id: targetId } });
    if (!target || !target.isActive || target.isBanned || target.isSystem) throw new NotFoundException();
    const conv = await this.prisma.$transaction(async tx => {
      await tx.$queryRawUnsafe('SELECT id FROM users WHERE id IN ($1,$2) ORDER BY id FOR UPDATE', userId, targetId);
      await assertNotBlocked(tx, userId, targetId);
      const existing = await tx.chatConversation.findFirst({ where: { type: 'DIRECT', OR: [
        { participant1Id: userId, participant2Id: targetId }, { participant1Id: targetId, participant2Id: userId },
      ] } });
      return existing || tx.chatConversation.create({ data: { type: 'DIRECT', participant1Id: userId, participant2Id: targetId, pairKey: pairKey(userId, targetId) } });
    });
    return this.conversationRow(conv, userId);
  }
  async getMyConversations(userId: string) {
    const rows = await this.prisma.chatConversation.findMany({
      where: {
        OR: [{ participant1Id: userId }, { participant2Id: userId }],
        states: { none: { userId, isHidden: true } },
      },
      orderBy: { lastMessageAt: 'desc' },
      take: 200,
    });
    if (!rows.length) return [];

    // Batch-load all participants, states, unread messages, and latest messages (<= 4 queries instead of 1,001 N+1).
    const convIds = rows.map(r => r.id);
    const participantIds = [...new Set(rows.flatMap(r => [r.participant1Id, r.participant2Id]).filter(Boolean) as string[])];

    const [users, states, unreadMessages, recentMessages] = await Promise.all([
      this.prisma.user.findMany({ where: { id: { in: participantIds } }, select: identitySelect }),
      this.prisma.chatParticipantState.findMany({ where: { conversationId: { in: convIds } } }),
      this.prisma.chatMessage.findMany({
        where: { conversationId: { in: convIds }, isDeleted: false, isRead: false },
        select: { conversationId: true, senderId: true, createdAt: true },
      }),
      this.prisma.chatMessage.findMany({
        where: { conversationId: { in: convIds }, isDeleted: false },
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
        distinct: ['conversationId'],
        select: { conversationId: true, text: true, mediaUrl: true, createdAt: true, senderId: true },
      }),
    ]);

    const userMap = new Map(users.map(u => [u.id, u]));
    const stateMap = new Map<string, any>();
    for (const s of states) stateMap.set(`${s.conversationId}:${s.userId}`, s);
    const latestMap = new Map(recentMessages.map(m => [m.conversationId, m]));
    const unreadByConv = new Map<string, Array<{ senderId: string; createdAt: Date }>>();
    for (const m of unreadMessages) {
      const list = unreadByConv.get(m.conversationId);
      if (list) list.push(m);
      else unreadByConv.set(m.conversationId, [m]);
    }

    return rows.map(conv => {
      const a = conv.participant1Id ? userMap.get(conv.participant1Id) : undefined;
      const b = conv.participant2Id ? userMap.get(conv.participant2Id) : undefined;
      const s1 = conv.participant1Id ? stateMap.get(`${conv.id}:${conv.participant1Id}`) : undefined;
      const s2 = conv.participant2Id ? stateMap.get(`${conv.id}:${conv.participant2Id}`) : undefined;
      const convUnread = unreadByConv.get(conv.id) || [];
      const countUnread = (participantId: string | null | undefined, state: any) => {
        if (!participantId) return 0;
        const clearedMs = state?.clearedAt ? new Date(state.clearedAt).getTime() : null;
        let total = 0;
        for (const msg of convUnread) {
          if (msg.senderId !== participantId && (clearedMs == null || msg.createdAt.getTime() > clearedMs)) {
            total++;
          }
        }
        return total;
      };
      const u1 = countUnread(conv.participant1Id, s1);
      const u2 = countUnread(conv.participant2Id, s2);
      const latest = latestMap.get(conv.id);
      return {
        ...conv,
        user1_id: conv.participant1Id,
        user2_id: conv.participant2Id,
        user1_name: a?.profile?.displayName || a?.username,
        user2_name: b?.profile?.displayName || b?.username,
        user1_avatar: a?.profile?.avatarUrl,
        user2_avatar: b?.profile?.avatarUrl,
        last_message: latest?.text || (latest?.mediaUrl ? 'Media' : null),
        last_message_at: latest?.createdAt || null,
        last_message_sender_id: latest?.senderId,
        user1_unread_count: u1,
        user2_unread_count: u2,
        user1_last_read_at: s1?.lastReadAt,
        user2_last_read_at: s2?.lastReadAt,
        otherUser: userId === conv.participant1Id ? b : a,
        unreadCount: userId === conv.participant1Id ? u1 : u2,
        created_at: conv.createdAt,
        updated_at: conv.updatedAt,
      };
    });
  }
  async getMessages(conversationId: string, userId: string, page = 1, limit = 50, offset?: number, includeDeleted = false, tombstones = false) {
    const conv = await this.assertCanAccessConversation(userId, conversationId);
    page = Math.max(1, Math.floor(Number(page) || 1));
    limit = Math.min(100, Math.max(1, Math.floor(Number(limit) || 50)));
    if (includeDeleted && (await this.prisma.user.findUnique({ where: { id: userId } }))?.role !== 'ADMIN') throw new ForbiddenException();
    const s = await this.state(userId, conversationId);
    const where = { conversationId, ...(includeDeleted || tombstones ? {} : { isDeleted: false }), ...(s?.clearedAt ? { createdAt: { gt: s.clearedAt } } : {}) };
    const [total, rows] = await Promise.all([this.prisma.chatMessage.count({ where }),
      this.prisma.chatMessage.findMany({ where, include: senderInclude, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
        skip: Math.max(0, Math.floor(Number(offset) || (page - 1) * limit)), take: limit })]);
    return { conversationId, total, page, limit, totalPages: Math.ceil(total / limit), items: rows.reverse().map(r => this.messageRow(r, conv, includeDeleted)) };
  }
  async sendMessage(userId: string, conversationId: string, body: any) {
    const conv = await this.assertCanAccessConversation(userId, conversationId);
    const text = body.message ?? body.text ?? '';
    const mediaUrl = body.attachment_url ?? body.mediaUrl;
    const mediaType = body.attachment_type ?? body.mediaType;
    const messageType = body.message_type || (mediaUrl ? 'file' : 'text');
    if (typeof text !== 'string' || text.length > 10000 || (!text.trim() && !mediaUrl) ||
        (mediaUrl != null && (typeof mediaUrl !== 'string' || mediaUrl.length > 2000)) ||
        (mediaType != null && (typeof mediaType !== 'string' || mediaType.length > 120)) ||
        !['text', 'voice', 'image', 'file', 'video'].includes(messageType)) throw new BadRequestException('Invalid message');
    for (const key of ['attachment_size', 'duration_seconds']) if (body[key] != null && (!Number.isInteger(body[key]) || body[key] < 0 || body[key] > 1000000000)) throw new BadRequestException(key);
    if (body.attachment_name != null && (typeof body.attachment_name !== 'string' || body.attachment_name.length > 255)) throw new BadRequestException('attachment_name');
    if (body.client_message_id != null && (typeof body.client_message_id !== 'string' || body.client_message_id.length > 100)) throw new BadRequestException('client_message_id');
    const saved = await this.prisma.$transaction(async tx => {
      // The same locks serialize sends with block operations and read receipts.
      const other = conv.participant1Id === userId ? conv.participant2Id : conv.participant1Id;
      await tx.$queryRawUnsafe('SELECT id FROM users WHERE id IN ($1,$2) ORDER BY id FOR UPDATE', userId, other || userId);
      if (conv.type === 'PUBLIC') {
        const profile = await tx.profile.findUnique({ where: { userId } });
        if (profile?.publicChatBlockedUntil && profile.publicChatBlockedUntil > new Date()) throw new ForbiddenException('[PUBLIC_CHAT_BLOCK] ' + (profile.publicChatBlockReason || 'Public chat is restricted'));
      } else await assertNotBlocked(tx, userId, other);
      if (body.client_message_id) {
        const duplicate = await tx.chatMessage.findUnique({ where: { conversationId_senderId_clientMessageId: { conversationId, senderId: userId, clientMessageId: body.client_message_id } }, include: senderInclude });
        if (duplicate) return duplicate;
      }
      const row = await tx.chatMessage.create({ data: { conversationId, senderId: userId, text: text.trim(), mediaUrl: mediaUrl || null,
        mediaType, messageType, attachmentName: body.attachment_name, attachmentSize: body.attachment_size,
        durationSeconds: body.duration_seconds, clientMessageId: body.client_message_id }, include: senderInclude });
      await tx.chatConversation.update({ where: { id: conversationId }, data: { lastMessage: text.trim() || 'Media', lastMessageAt: row.createdAt } });
      await tx.chatParticipantState.updateMany({ where: { conversationId }, data: { isHidden: false } });
      if (other) {
        const presence = await tx.chatParticipantState.findUnique({ where: { conversationId_userId: { conversationId, userId: other } } });
        if (!presence?.activeUntil || presence.activeUntil < new Date()) {
          await tx.notification.create({ data: { userId: other, title: 'پیام جدید', body: text.trim().slice(0, 120) || 'Media', type: 'CHAT',
            data: { conversation_id: conversationId, sender_id: userId, message_id: row.id } } });
        }
      }
      return row;
    });
    const dto = this.messageRow(saved, conv);
    this.events?.room(conversationId, 'new_message', dto);
    const recipient = conv.participant1Id === userId ? conv.participant2Id : conv.participant1Id;
    if (recipient) this.events?.user(recipient, 'notification_changed', { refresh: true });
    await this.publishConversation(conv);
    return dto;
  }
  async editMessage(userId: string, messageId: string, body: any) {
    const row = await this.prisma.chatMessage.findUnique({ where: { id: messageId } });
    if (!row) throw new NotFoundException();
    const conv = await this.assertCanAccessConversation(userId, row.conversationId);
    const actor = await this.prisma.user.findUnique({ where: { id: userId }, select: { role: true } });
    const deleting = body.is_deleted === true;
    const restoring = body.is_deleted === false;
    const moderator = conv.type === 'PUBLIC' && actor?.role === 'ADMIN';
    if (restoring && !moderator) throw new ForbiddenException();
    if (row.senderId !== userId && !((deleting || restoring) && moderator)) throw new ForbiddenException();
    if (!deleting && !restoring && (typeof body.message !== 'string' || !body.message.trim() || body.message.length > 10000 || row.isDeleted)) throw new BadRequestException('Invalid message');
    const updated = await this.prisma.chatMessage.update({ where: { id: messageId },
      data: deleting ? { isDeleted: true } : restoring ? { isDeleted: false } : { text: body.message.trim() }, include: senderInclude });
    const dto = this.messageRow(updated, conv);
    this.events?.room(conv.id, 'message_updated', dto);
    await this.publishConversation(conv);
    return dto;
  }
  async markAsRead(conversationId: string, userId: string) {
    const conv = await this.assertCanAccessConversation(userId, conversationId);
    const readAt = new Date();
    await this.prisma.$transaction(async tx => {
      await tx.$queryRawUnsafe('SELECT id FROM users WHERE id = $1 FOR UPDATE', userId);
      await tx.chatParticipantState.upsert({ where: { conversationId_userId: { conversationId, userId } },
        create: { conversationId, userId, lastReadAt: readAt }, update: { lastReadAt: readAt } });
      if (conv.type !== 'PUBLIC') await tx.chatMessage.updateMany({ where: { conversationId, senderId: { not: userId }, createdAt: { lte: readAt }, isRead: false }, data: { isRead: true } });
    });
    this.events?.room(conversationId, 'messages_read', { conversation_id: conversationId, reader_id: userId, read_at: readAt });
    await this.publishConversation(conv);
    return { success: true };
  }
  async publicUnread(userId: string) {
    await this.publicConversation();
    const state = await this.state(userId, PUBLIC_CHAT_ID);
    const count = await this.prisma.chatMessage.count({ where: { conversationId: PUBLIC_CHAT_ID, senderId: { not: userId }, isDeleted: false,
      ...(state?.lastReadAt ? { createdAt: { gt: state.lastReadAt } } : {}) } });
    return { count };
  }
  async deleteConversation(userId: string, id: string) {
    const conv = await this.assertCanAccessConversation(userId, id);
    if (conv.type === 'PUBLIC') throw new ForbiddenException();
    await this.prisma.chatParticipantState.upsert({ where: { conversationId_userId: { conversationId: id, userId } },
      create: { conversationId: id, userId, isHidden: true, clearedAt: new Date() },
      update: { isHidden: true, clearedAt: new Date(), activeUntil: null } });
    this.events?.user(userId, 'conversation_deleted', { id });
    return { success: true };
  }
  async setPresence(userId: string, conversationId: string, active: boolean) {
    await this.assertCanAccessConversation(userId, conversationId);
    const activeUntil = active ? new Date(Date.now() + 60000) : null;
    await this.prisma.chatParticipantState.upsert({ where: { conversationId_userId: { conversationId, userId } },
      create: { conversationId, userId, activeUntil }, update: { activeUntil } });
    this.events?.room(conversationId, 'chat_presence_changed', { conversation_id: conversationId, user_id: userId, is_active: active });
    return { success: true };
  }
  async clearPresence(userId: string) {
    await this.prisma.chatParticipantState.updateMany({ where: { userId }, data: { activeUntil: null } });
    return { success: true };
  }
  async presence(userId: string, conversationId?: string, targetId?: string) {
    if (conversationId) await this.assertCanAccessConversation(userId, conversationId);
    return this.prisma.chatParticipantState.findMany({ where: { activeUntil: { gt: new Date() },
      ...(conversationId ? { conversationId } : { conversation: { OR: [{ participant1Id: userId }, { participant2Id: userId }] } }),
      ...(targetId ? { userId: targetId } : {}) },
      select: { userId: true, conversationId: true, activeUntil: true }, take: 100 });
  }
  async blockedPublicUsers(userId: string) {
    if ((await this.prisma.user.findUnique({ where: { id: userId } }))?.role !== 'ADMIN') throw new ForbiddenException();
    const rows = await this.prisma.profile.findMany({ where: { publicChatBlockedUntil: { gt: new Date() } }, include: { user: { select: identitySelect } } });
    return rows.map(r => ({ id: r.userId, username: r.user.username, first_name: r.firstName, last_name: r.lastName,
      public_chat_blocked_until: r.publicChatBlockedUntil, public_chat_block_reason: r.publicChatBlockReason }));
  }
  async moderate(userId: string, targetId: string, body: any) {
    const actor = await this.prisma.user.findUnique({ where: { id: userId } });
    if (actor?.role !== 'ADMIN') throw new ForbiddenException();
    const until = body.blocked_until ? new Date(body.blocked_until) : null;
    if ((until && Number.isNaN(until.getTime())) || (body.reason != null && (typeof body.reason !== 'string' || body.reason.length > 500))) throw new BadRequestException();
    await this.prisma.profile.update({ where: { userId: targetId }, data: { publicChatBlockedUntil: until, publicChatBlockReason: body.reason || null } });
    return { success: true };
  }
}
