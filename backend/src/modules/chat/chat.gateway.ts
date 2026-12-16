import { Logger, Optional } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import {
  ConnectedSocket,
  MessageBody,
  OnGatewayConnection,
  OnGatewayDisconnect,
  OnGatewayInit,
  SubscribeMessage,
  WebSocketGateway,
  WebSocketServer,
  WsException,
} from '@nestjs/websockets';
import { Server, Socket } from 'socket.io';
import { PrismaService } from '../../prisma/prisma.service';
import { ChatService } from './chat.service';
import { RealtimeService } from '../../common/realtime.module';

function wsCorsOrigin(origin: string | undefined, callback: (err: Error | null, allow?: boolean) => void) {
  const isProd = process.env.NODE_ENV === 'production';
  const allowed = (process.env.CORS_ORIGINS || '').split(',').map((v) => v.trim()).filter(Boolean);
  const localDevelopment = !isProd && /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin || '');
  callback(null, !origin || localDevelopment || allowed.includes(origin));
}

@WebSocketGateway({
  cors: { origin: wsCorsOrigin, credentials: true },
  namespace: '/chat',
})
export class ChatGateway implements OnGatewayInit, OnGatewayConnection, OnGatewayDisconnect {
  @WebSocketServer()
  server: Server;

  private readonly logger = new Logger(ChatGateway.name);
  private onlineUsers = new Map<string, Set<string>>();

  constructor(
    private jwtService: JwtService,
    private prisma: PrismaService,
    private chatService: ChatService,
    @Optional() private events?: RealtimeService,
  ) {}

  afterInit(server: Server) {
    if (this.events) this.events.server = server;
    // Namespace middleware completes authentication before Socket.IO sends CONNECT.
    server.use(async (client, next) => {
      try {
        await this.authenticate(client);
        next();
      } catch {
        next(new Error('Authentication failed'));
      }
    });
  }

  private async authenticate(client: Socket) {
    // Reject query-string JWTs to prevent leaking tokens in access logs/referrers.
    const token = client.handshake.auth?.token ||
      client.handshake.headers?.authorization?.replace(/^Bearer\s+/i, '');
    if (!token) throw new Error('Missing token');
    const payload = this.jwtService.verify(token);
    if (!payload.sub || !payload.phone || !payload.role || (payload.typ && payload.typ !== 'access')) {
      throw new Error('Invalid access token');
    }
    const user = await this.prisma.user.findUnique({ where: { id: payload.sub } });
    if (!user || !user.isActive || user.isBanned || user.isSystem) throw new Error('Account unavailable');
    client.data.userId = user.id || payload.sub;
    client.data.tokenExp = typeof payload.exp === 'number' ? payload.exp : undefined;
  }

  async handleConnection(client: Socket) {
    try {
      if (!client.data.userId) await this.authenticate(client);
      const userId = client.data.userId;
      const sockets = this.onlineUsers.get(userId) || new Set<string>();
      sockets.add(client.id);
      this.onlineUsers.set(userId, sockets);

      // Join personal user notification room
      client.join(`user_${userId}`);

      this.logger.log(`Socket connected: ${client.id} (User: ${userId})`);
      this.server.emit('presence_update', {
        userId,
        isOnline: true,
      });
    } catch {
      client.disconnect();
    }
  }

  handleDisconnect(client: Socket) {
    const userId = client.data?.userId;
    if (userId) {
      const sockets = this.onlineUsers.get(userId);
      sockets?.delete(client.id);
      if (sockets?.size) return;
      this.onlineUsers.delete(userId);
      this.logger.log(`Socket disconnected: ${client.id} (User: ${userId})`);
      this.server.emit('presence_update', {
        userId,
        isOnline: false,
      });
    }
  }

  @SubscribeMessage('join_room')
  async handleJoinRoom(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { conversationId: string },
  ) {
    await this.authorize(client, data?.conversationId);
    if (data?.conversationId) {
      await client.join(data.conversationId);
      this.logger.log(`User ${client.data.userId} joined conversation ${data.conversationId}`);
      return { joined: data.conversationId };
    }
  }

  @SubscribeMessage('leave_room')
  handleLeaveRoom(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { conversationId: string },
  ) {
    if (data?.conversationId) {
      client.leave(data.conversationId);
    }
  }

  @SubscribeMessage('join_channel')
  async handleJoinChannel(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { channel: string },
  ) {
    // Notification channels are personal; conversation rooms use join_room.
    const userId = await this.authenticatedUser(client);
    if (data?.channel !== `user_${userId}`) throw new WsException('Channel access denied');
    await client.join(data.channel);
  }

  @SubscribeMessage('leave_channel')
  handleLeaveChannel(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { channel: string },
  ) {
    if (data?.channel) {
      client.leave(data.channel);
    }
  }

  @SubscribeMessage('typing')
  async handleTyping(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { conversationId: string; isTyping: boolean },
  ) {
    await this.authorize(client, data?.conversationId);
    if (data?.conversationId) {
      client.to(data.conversationId).emit('user_typing', {
        userId: client.data.userId,
        conversationId: data.conversationId,
        isTyping: data.isTyping,
      });
    }
  }

  @SubscribeMessage('send_message')
  async handleSendMessage(
    @ConnectedSocket() client: Socket,
    @MessageBody()
    data: {
      conversationId: string;
      text?: string;
      mediaUrl?: string;
      mediaType?: string;
    },
  ) {
    const senderId = await this.authorize(client, data?.conversationId);
    for (const field of ['text', 'mediaUrl', 'mediaType']) {
      if (data[field] !== undefined && typeof data[field] !== 'string') throw new WsException('Invalid message');
    }
    if ((!data.text?.trim() && !data.mediaUrl) || (data.text?.length || 0) > 10000) {
      throw new WsException('Invalid message');
    }

    try {
      return await this.chatService.sendMessage(senderId, data.conversationId, data);
    } catch (error) {
      throw new WsException(error instanceof Error ? error.message : 'Message failed');
    }
  }

  private async authenticatedUser(client: Socket) {
    const userId = client.data?.userId;
    if (!userId) throw new WsException('Authentication required');
    if (typeof client.data?.tokenExp === 'number' && client.data.tokenExp * 1000 <= Date.now()) {
      client.disconnect?.();
      throw new WsException('Token expired');
    }
    const user = await this.prisma.user.findUnique({ where: { id: userId } });
    if (!user || !user.isActive || user.isBanned || user.isSystem) {
      client.disconnect?.();
      throw new WsException('Account unavailable');
    }
    return userId as string;
  }

  private async authorize(client: Socket, conversationId?: string) {
    const userId = await this.authenticatedUser(client);
    try {
      await this.chatService.assertCanAccessConversation(userId, conversationId);
    } catch {
      throw new WsException('Conversation access denied');
    }
    return userId;
  }
}
