import { Logger } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import {
  ConnectedSocket,
  MessageBody,
  OnGatewayConnection,
  OnGatewayDisconnect,
  SubscribeMessage,
  WebSocketGateway,
  WebSocketServer,
} from '@nestjs/websockets';
import { Server, Socket } from 'socket.io';
import { PrismaService } from '../../prisma/prisma.service';

@WebSocketGateway({
  cors: { origin: '*' },
  namespace: '/chat',
})
export class ChatGateway implements OnGatewayConnection, OnGatewayDisconnect {
  @WebSocketServer()
  server: Server;

  private readonly logger = new Logger(ChatGateway.name);
  private onlineUsers = new Map<string, string>(); // userId -> socketId

  constructor(
    private jwtService: JwtService,
    private prisma: PrismaService,
  ) {}

  async handleConnection(client: Socket) {
    try {
      const token =
        client.handshake.auth?.token ||
        (client.handshake.query?.token as string) ||
        client.handshake.headers?.authorization?.replace('Bearer ', '');

      if (!token) {
        client.disconnect();
        return;
      }

      const payload = this.jwtService.verify(token);
      client.data.userId = payload.sub;
      this.onlineUsers.set(payload.sub, client.id);

      // Join personal user notification room
      client.join(`user_${payload.sub}`);

      this.logger.log(`Socket connected: ${client.id} (User: ${payload.sub})`);
      this.server.emit('presence_update', {
        userId: payload.sub,
        isOnline: true,
      });
    } catch {
      client.disconnect();
    }
  }

  handleDisconnect(client: Socket) {
    const userId = client.data?.userId;
    if (userId) {
      this.onlineUsers.delete(userId);
      this.logger.log(`Socket disconnected: ${client.id} (User: ${userId})`);
      this.server.emit('presence_update', {
        userId,
        isOnline: false,
      });
    }
  }

  @SubscribeMessage('join_room')
  handleJoinRoom(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { conversationId: string },
  ) {
    if (data?.conversationId) {
      client.join(data.conversationId);
      this.logger.log(`User ${client.data.userId} joined conversation ${data.conversationId}`);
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
  handleJoinChannel(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { channel: string },
  ) {
    if (data?.channel) {
      client.join(data.channel);
    }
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
  handleTyping(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { conversationId: string; isTyping: boolean },
  ) {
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
    const senderId = client.data.userId;
    if (!senderId || !data.conversationId) return;

    // Save message to database
    const message = await this.prisma.chatMessage.create({
      data: {
        conversationId: data.conversationId,
        senderId,
        text: data.text,
        mediaUrl: data.mediaUrl,
        mediaType: data.mediaType,
      },
      include: {
        sender: {
          select: {
            id: true,
            username: true,
            profile: { select: { displayName: true, avatarUrl: true } },
          },
        },
      },
    });

    // Update conversation last message
    await this.prisma.chatConversation.update({
      where: { id: data.conversationId },
      data: {
        lastMessage: data.text || 'رسانه ارسالی',
        lastMessageAt: new Date(),
      },
    });

    // Emit to conversation room
    this.server.to(data.conversationId).emit('new_message', message);

    return message;
  }
}
