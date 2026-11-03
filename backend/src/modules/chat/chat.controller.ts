import { Body, Controller, Get, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { ChatService } from './chat.service';

@ApiTags('Chat & Messaging')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('chat')
export class ChatController {
  constructor(private readonly chatService: ChatService) {}

  @Get('conversations')
  @ApiOperation({ summary: 'دریافت لیست گفتگوهای کاربر جاری' })
  async getMyConversations(@CurrentUser('id') userId: string) {
    return this.chatService.getMyConversations(userId);
  }

  @Post('conversations/direct/:targetUserId')
  @ApiOperation({ summary: 'ایجاد یا دریافت گفتگوی دوطرفه با کاربر مشخص' })
  async getOrCreateDirect(
    @CurrentUser('id') userId: string,
    @Param('targetUserId') targetUserId: string,
  ) {
    return this.chatService.getOrCreateDirectConversation(userId, targetUserId);
  }

  @Get('conversations/:id/messages')
  @ApiOperation({ summary: 'دریافت پیام‌های یک گفتگو' })
  @ApiQuery({ name: 'page', required: false })
  @ApiQuery({ name: 'limit', required: false })
  async getMessages(
    @Param('id') conversationId: string,
    @Query('page') page?: number,
    @Query('limit') limit?: number,
  ) {
    return this.chatService.getMessages(conversationId, page, limit);
  }

  @Patch('conversations/:id/read')
  @ApiOperation({ summary: 'علامت‌گذاری پیام‌های گفتگو به عنوان خوانده شده' })
  async markAsRead(
    @CurrentUser('id') userId: string,
    @Param('id') conversationId: string,
  ) {
    return this.chatService.markAsRead(conversationId, userId);
  }
}
