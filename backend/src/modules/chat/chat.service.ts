import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { ConversationType } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service';

@Injectable()
export class ChatService {
  constructor(private prisma: PrismaService) {}

  /**
   * Get existing direct conversation between two users or create a new one.
   */
  async getOrCreateDirectConversation(userId: string, targetUserId: string) {
    if (userId === targetUserId) {
      throw new BadRequestException('امکان گفتگوی مستقیم با خودتان وجود ندارد');
    }

    // Look for existing conversation
    let conv = await this.prisma.chatConversation.findFirst({
      where: {
        type: ConversationType.DIRECT,
        OR: [
          { participant1Id: userId, participant2Id: targetUserId },
          { participant1Id: targetUserId, participant2Id: userId },
        ],
      },
    });

    if (!conv) {
      conv = await this.prisma.chatConversation.create({
        data: {
          type: ConversationType.DIRECT,
          participant1Id: userId,
          participant2Id: targetUserId,
        },
      });
    }

    return conv;
  }

  /**
   * Get all conversations for current user with unread count and other participant details.
   */
  async getMyConversations(userId: string) {
    const conversations = await this.prisma.chatConversation.findMany({
      where: {
        OR: [{ participant1Id: userId }, { participant2Id: userId }],
      },
      orderBy: { lastMessageAt: 'desc' },
      take: 50,
    });

    // Populate other participant details
    const result = await Promise.all(
      conversations.map(async (conv) => {
        const otherUserId = conv.participant1Id === userId ? conv.participant2Id : conv.participant1Id;
        const otherUser = otherUserId
          ? await this.prisma.user.findUnique({
              where: { id: otherUserId },
              select: {
                id: true,
                username: true,
                role: true,
                profile: {
                  select: {
                    displayName: true,
                    avatarUrl: true,
                  },
                },
              },
            })
          : null;

        const unreadCount = await this.prisma.chatMessage.count({
          where: {
            conversationId: conv.id,
            senderId: { not: userId },
            isRead: false,
          },
        });

        return {
          ...conv,
          otherUser,
          unreadCount,
        };
      }),
    );

    return result;
  }

  /**
   * Get messages for conversation with pagination.
   */
  async getMessages(conversationId: string, page = 1, limit = 50) {
    const skip = (page - 1) * limit;

    const [total, items] = await Promise.all([
      this.prisma.chatMessage.count({ where: { conversationId } }),
      this.prisma.chatMessage.findMany({
        where: { conversationId },
        include: {
          sender: {
            select: {
              id: true,
              username: true,
              profile: { select: { displayName: true, avatarUrl: true } },
            },
          },
        },
        orderBy: { createdAt: 'desc' },
        skip,
        take: limit,
      }),
    ]);

    return {
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
      items: items.reverse(), // chronologically ordered for client chat bubble view
    };
  }

  /**
   * Mark all unread messages in conversation as read.
   */
  async markAsRead(conversationId: string, userId: string) {
    await this.prisma.chatMessage.updateMany({
      where: {
        conversationId,
        senderId: { not: userId },
        isRead: false,
      },
      data: { isRead: true },
    });
    return { success: true };
  }
}
