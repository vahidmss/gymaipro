import { Body, Controller, Delete, Get, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { NotificationsService } from './notifications.service';
@ApiTags('Notifications')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('notifications')
export class NotificationsController {
  constructor(private readonly service: NotificationsService) {}
  @Get() list(@CurrentUser('id') user: string, @Query() query: any) { return this.service.getNotifications(user, query); }
  @Get('unread-count') unread(@CurrentUser('id') user: string) { return this.service.unread(user); }
  @Post() create(@CurrentUser('id') user: string, @Body() body: any) { return this.service.create(user, body); }
  @Patch('read-all') all(@CurrentUser('id') user: string) { return this.service.markAllAsRead(user); }
  @Patch(':id/read') read(@CurrentUser('id') user: string, @Param('id') id: string) { return this.service.markAsRead(id, user); }
  @Delete('read') removeRead(@CurrentUser('id') user: string) { return this.service.remove(user); }
  @Delete(':id') remove(@CurrentUser('id') user: string, @Param('id') id: string) { return this.service.remove(user, id); }
}
