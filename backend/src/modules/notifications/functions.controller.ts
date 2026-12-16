import {
  BadRequestException,
  Body,
  Controller,
  ForbiddenException,
  Logger,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { randomUUID } from 'crypto';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RateLimit } from '../../common/guards/rate-limit.guard';
import { RealtimeService } from '../../common/realtime.module';
import { PrismaService } from '../../prisma/prisma.service';
import { SmsService } from '../sms/sms.service';
import { FcmPushService } from './fcm-push.service';

@ApiTags('Server Functions')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('functions')
export class FunctionsController {
  private readonly logger = new Logger(FunctionsController.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly fcm: FcmPushService,
    private readonly sms: SmsService,
    private readonly events: RealtimeService,
  ) {}

  private async canNotifyUser(actorId: string, targetUserId: string): Promise<boolean> {
    if (actorId === targetUserId) return true;
    const actor = await this.prisma.user.findUnique({ where: { id: actorId }, select: { role: true } });
    if (actor?.role === 'ADMIN') return true;
    const [relation, conversation] = await Promise.all([
      this.prisma.trainerClientRelation.findFirst({
        where: {
          status: 'ACCEPTED',
          OR: [
            { trainerId: actorId, athleteId: targetUserId },
            { trainerId: targetUserId, athleteId: actorId },
          ],
        },
        select: { id: true },
      }),
      this.prisma.chatConversation.findFirst({
        where: {
          type: 'DIRECT',
          OR: [
            { participant1Id: actorId, participant2Id: targetUserId },
            { participant1Id: targetUserId, participant2Id: actorId },
          ],
        },
        select: { id: true },
      }),
    ]);
    return Boolean(relation || conversation);
  }

  @RateLimit(30, 60)
  @Post('send-notifications')
  @ApiOperation({ summary: 'ارسال نوتیفیکیشن مجاز (پوش FCM + realtime) برای کاربر هدف' })
  async sendNotifications(@CurrentUser('id') actorId: string, @Body() body: any) {
    const targetUserId = String(body?.user_id || body?.userId || actorId).trim();
    const title = String(body?.title || '').trim().slice(0, 200);
    const message = String(body?.body || body?.message || '').trim().slice(0, 1000);
    if (!title || !message) {
      throw new BadRequestException('عنوان و متن اعلان الزامی است');
    }
    if (!(await this.canNotifyUser(actorId, targetUserId))) {
      throw new ForbiddenException('اجازه ارسال اعلان برای این کاربر را ندارید');
    }

    const pushResult = await this.fcm.sendToUser(targetUserId, {
      title,
      body: message,
      data: typeof body?.data === 'object' && body?.data ? body.data : undefined,
    });
    this.events.user(targetUserId, 'notification_changed', { refresh: true });

    return {
      success: true,
      delivered: pushResult.sent > 0,
      ...pushResult,
    };
  }

  @RateLimit(60, 60)
  @Post('send-chat-notification')
  @ApiOperation({ summary: 'ارسال پوش نوتیفیکیشن پیام چت با بررسی عضویت مکالمه' })
  async sendChatNotification(@CurrentUser('id') actorId: string, @Body() body: any) {
    const conversationId = String(body?.conversation_id || body?.conversationId || '').trim();
    const title = String(body?.title || body?.sender_name || 'پیام جدید').trim().slice(0, 120);
    const message = String(body?.body || body?.message || 'پیام جدید دریافت شد').trim().slice(0, 500);
    if (!conversationId) {
      throw new BadRequestException('شناسه مکالمه الزامی است');
    }

    const conv = await this.prisma.chatConversation.findUnique({ where: { id: conversationId } });
    if (!conv || conv.type !== 'DIRECT' || (conv.participant1Id !== actorId && conv.participant2Id !== actorId)) {
      throw new ForbiddenException('دسترسی به این مکالمه مجاز نیست');
    }
    const recipientId = conv.participant1Id === actorId ? conv.participant2Id : conv.participant1Id;
    if (!recipientId) {
      throw new BadRequestException('گیرنده معتبر یافت نشد');
    }

    const pushResult = await this.fcm.sendToUser(recipientId, {
      title,
      body: message,
      data: { type: 'chat', conversation_id: conversationId, sender_id: actorId },
    });
    return { success: true, delivered: pushResult.sent > 0, ...pushResult };
  }

  @RateLimit(10, 60)
  @Post('send-program-sms')
  @ApiOperation({ summary: 'ارسال پیامک اطلاع‌رسانی برنامه با احراز رابطه مربی/شاگرد در سرور' })
  async sendProgramSms(@CurrentUser('id') actorId: string, @Body() body: any) {
    const eventType = String(body?.event || body?.type || '').trim();
    const targetUserId = String(body?.target_user_id || body?.user_id || body?.trainer_id || '').trim();
    if (!targetUserId) {
      throw new BadRequestException('شناسه کاربر هدف الزامی است');
    }

    const [relation, purchase] = await Promise.all([
      this.prisma.trainerClientRelation.findFirst({
        where: {
          status: 'ACCEPTED',
          OR: [
            { trainerId: actorId, athleteId: targetUserId },
            { trainerId: targetUserId, athleteId: actorId },
          ],
        },
        select: { id: true },
      }),
      this.prisma.trainerPurchase.findFirst({
        where: {
          order: { status: 'completed' },
          OR: [
            { trainerId: actorId, userId: targetUserId },
            { trainerId: targetUserId, userId: actorId },
          ],
        },
        select: { id: true },
      }),
    ]);

    if (!relation && !purchase) {
      throw new ForbiddenException('رابطه یا خرید معتبری برای ارسال پیامک یافت نشد');
    }

    const target = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      select: { phone: true, username: true, profile: { select: { displayName: true } } },
    });
    if (!target?.phone) {
      throw new BadRequestException('شماره تلفن کاربر هدف ثبت نشده است');
    }

    const displayName = (target.profile?.displayName || target.username || 'کاربر').slice(0, 60);
    const sent =
      eventType === 'trainer_request'
        ? await this.sms.notifyTrainerOfRequest(target.phone, displayName)
        : await this.sms.notifyUserOfPurchase(target.phone, displayName);

    return { success: sent };
  }

  @RateLimit(10, 60)
  @Post('alert-client-crash')
  @ApiOperation({ summary: 'ثبت گزارش خطای پالایش‌شده کلاینت' })
  async alertClientCrash(@CurrentUser('id') actorId: string, @Body() body: any) {
    const serialized = JSON.stringify(body || {});
    if (serialized.length > 16_384) {
      throw new BadRequestException('حجم گزارش خطا بیش از حد مجاز است');
    }
    const summary = String(body?.error || body?.message || 'client_crash').slice(0, 500);
    const platform = String(body?.platform || 'unknown').slice(0, 64);
    const appVersion = String(body?.app_version || body?.version || 'unknown').slice(0, 32);

    this.logger.error(`[CLIENT_CRASH] user=${actorId} platform=${platform} v=${appVersion} err=${summary}`);
    if (this.prisma.clientDocument?.create) {
      await this.prisma.clientDocument.create({
        data: {
          userId: actorId,
          kind: 'client_crash_reports',
          key: `crash:${Date.now()}:${randomUUID().slice(0, 8)}`,
          data: {
            summary,
            platform,
            app_version: appVersion,
            screen: String(body?.screen || '').slice(0, 120),
            recorded_at: new Date().toISOString(),
          },
        },
      }).catch(() => {});
    }
    return { success: true };
  }
}
