import { Body, Controller, Delete, Get, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { ChatService, PUBLIC_CHAT_ID } from './chat.service';

@ApiTags('Chat & Messaging')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('chat')
export class ChatController {
  constructor(private readonly chatService: ChatService) {}

  @Get('public/messages')
  async publicMessages(@CurrentUser('id') user: string, @Query('limit') limit?: number, @Query('offset') offset?: number, @Query('include_deleted') deleted?: string) {
    await this.chatService.publicConversation();
    return this.chatService.getMessages(PUBLIC_CHAT_ID, user, 1, limit, offset, deleted === 'true');
  }
  @Post('public/messages')
  async publicSend(@CurrentUser('id') user: string, @Body() body: any) {
    await this.chatService.publicConversation();
    return this.chatService.sendMessage(user, PUBLIC_CHAT_ID, body);
  }
  @Get('public/unread')
  publicUnread(@CurrentUser('id') user: string) { return this.chatService.publicUnread(user); }
  @Post('public/read')
  async publicRead(@CurrentUser('id') user: string) {
    await this.chatService.publicConversation();
    return this.chatService.markAsRead(PUBLIC_CHAT_ID, user);
  }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Get('public/moderation')
  blocked(@CurrentUser('id') user: string) { return this.chatService.blockedPublicUsers(user); }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Patch('public/moderation/:userId')
  moderate(@CurrentUser('id') user: string, @Param('userId') target: string, @Body() body: any) { return this.chatService.moderate(user, target, body); }
  @Get('presence')
  presence(@CurrentUser('id') user: string, @Query('conversation_id') conversation?: string, @Query('user_id') target?: string) { return this.chatService.presence(user, conversation, target); }
  @Post('presence')
  setPresence(@CurrentUser('id') user: string, @Body() body: any) { return this.chatService.setPresence(user, body.conversation_id, body.is_active === true); }
  @Delete('presence')
  clearPresence(@CurrentUser('id') user: string) { return this.chatService.clearPresence(user); }
  @Post('conversations/:id/messages')
  send(@CurrentUser('id') user: string, @Param('id') id: string, @Body() body: any) { return this.chatService.sendMessage(user, id, body); }
  @Patch('messages/:id')
  edit(@CurrentUser('id') user: string, @Param('id') id: string, @Body() body: any) { return this.chatService.editMessage(user, id, body); }
  @Delete('messages/:id')
  delete(@CurrentUser('id') user: string, @Param('id') id: string) { return this.chatService.editMessage(user, id, { is_deleted: true }); }
  @Delete('conversations/:id')
  deleteConversation(@CurrentUser('id') user: string, @Param('id') id: string) { return this.chatService.deleteConversation(user, id); }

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
    @CurrentUser('id') userId: string,
    @Param('id') conversationId: string,
    @Query('page') page?: number,
    @Query('limit') limit?: number,
    @Query('offset') offset?: number,
    @Query('with_tombstones') tombstones?: string,
  ) {
    return this.chatService.getMessages(conversationId, userId, page, limit, offset, false, tombstones === 'true');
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
