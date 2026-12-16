import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { FinanceSessionGuard } from '../finance/finance-session.guard';
import { AdminConsoleService } from './admin-console.service';
import {
  ModerateUserDto,
  ModerationReasonDto,
  RecordClientAuditDto,
  ReviewCustomExerciseDto,
  ToggleChannelDto,
  TriageCrashDto,
  UpsertAdminExercisesDto,
} from './dto/admin-console.dto';

@ApiTags('Admin Console')
@ApiBearerAuth()
@Controller('admin/console')
@UseGuards(JwtAuthGuard, RolesGuard, FinanceSessionGuard)
@Roles(Role.ADMIN)
export class AdminConsoleController {
  constructor(private readonly consoleService: AdminConsoleService) {}

  @Get('summary')
  @ApiOperation({ summary: 'نمای فرماندهی ادمین: KPIها، صف فوری، سلامت سیستم و آخرین ممیزی‌ها' })
  getSummary(@CurrentUser('id') actor: string) {
    return this.consoleService.getCommandSummary(actor);
  }

  @Get('users/:id/detail')
  @ApiOperation({ summary: 'پرونده ۳۶۰ درجه کاربر برای ادمین' })
  getUser360(@Param('id') id: string) {
    return this.consoleService.getUser360(id);
  }

  @Patch('users/:id/moderate')
  @ApiOperation({ summary: 'تغییر نقش یا مسدودسازی/رفع مسدودیت کاربر با ثبت دلیل و ممیزی' })
  moderateUser(
    @CurrentUser('id') actor: string,
    @Param('id') id: string,
    @Body() dto: ModerateUserDto,
  ) {
    return this.consoleService.moderateUser(actor, id, dto);
  }

  @Get('custom-exercises')
  @ApiOperation({ summary: 'صف بررسی و تأیید حرکات اختصاصی مربیان' })
  listCustomExercises(@Query('status') status?: string) {
    return this.consoleService.listCustomExercises(status || 'pending');
  }

  @Patch('custom-exercises/:id/review')
  @ApiOperation({ summary: 'تأیید یا رد حرکت اختصاصی مربی با ثبت ممیزی' })
  reviewCustomExercise(
    @CurrentUser('id') actor: string,
    @Param('id') id: string,
    @Body() dto: ReviewCustomExerciseDto,
  ) {
    return this.consoleService.reviewCustomExercise(actor, id, dto);
  }

  @Get('channels')
  @ApiOperation({ summary: 'فهرست کانال‌ها و پست‌های اخیر مربیان برای نظارت' })
  listChannels() {
    return this.consoleService.listChannelsAndPosts();
  }

  @Patch('channels/:id/toggle')
  @ApiOperation({ summary: 'فعال یا غیرفعال‌سازی کانال مربی توسط ادمین' })
  toggleChannel(
    @CurrentUser('id') actor: string,
    @Param('id') id: string,
    @Body() dto: ToggleChannelDto,
  ) {
    return this.consoleService.toggleChannel(actor, id, dto);
  }

  @Delete('channel-posts/:id')
  @ApiOperation({ summary: 'حذف پست نامناسب از کانال مربی توسط ادمین' })
  deleteChannelPost(
    @CurrentUser('id') actor: string,
    @Param('id') id: string,
    @Body() dto: ModerationReasonDto,
  ) {
    return this.consoleService.deleteChannelPost(actor, id, dto?.reason);
  }

  @Get('reviews')
  @ApiOperation({ summary: 'فهرست نظرات ثبت‌شده برای مربیان جهت نظارت' })
  listReviews(@Query('search') search?: string) {
    return this.consoleService.listReviews(search);
  }

  @Delete('reviews/:id')
  @ApiOperation({ summary: 'حذف نظر اسپم یا نامناسب و بازمحاسبه امتیاز مربی' })
  deleteReview(
    @CurrentUser('id') actor: string,
    @Param('id') id: string,
    @Body() dto: ModerationReasonDto,
  ) {
    return this.consoleService.deleteReview(actor, id, dto?.reason);
  }

  @Get('crashes')
  @ApiOperation({ summary: 'فهرست کرش‌های کل پلتفرم با فیلتر وضعیت و پلتفرم' })
  listCrashes(
    @Query('status') status?: string,
    @Query('platform') platform?: string,
    @Query('fatalOnly') fatalOnly?: string,
    @Query('search') search?: string,
  ) {
    return this.consoleService.listPlatformCrashes({
      status,
      platform,
      fatalOnly,
      search,
    });
  }

  @Patch('crashes/:id/triage')
  @ApiOperation({ summary: 'به‌روزرسانی وضعیت تریاژ گزارش کرش' })
  triageCrash(
    @CurrentUser('id') actor: string,
    @Param('id') id: string,
    @Body() dto: TriageCrashDto,
  ) {
    return this.consoleService.triageCrash(actor, id, dto);
  }

  @Post('exercises/upsert')
  @ApiOperation({ summary: 'همگام‌سازی و ذخیره دسته‌جمعی حرکات کاتالوگ توسط ادمین' })
  upsertExercises(
    @CurrentUser('id') actor: string,
    @Body() dto: UpsertAdminExercisesDto,
  ) {
    return this.consoleService.upsertExercises(actor, dto.items);
  }

  @Get('audit')
  @ApiOperation({ summary: 'گزارش ممیزی تغییرناپذیر اقدامات ادمین و عملیات مالی' })
  listAuditLogs(
    @Query('module') module?: string,
    @Query('severity') severity?: string,
    @Query('search') search?: string,
    @Query('limit') limit?: number,
    @Query('offset') offset?: number,
  ) {
    return this.consoleService.listAuditLogs({
      module,
      severity,
      search,
      limit,
      offset,
    });
  }

  @Post('audit')
  @ApiOperation({ summary: 'ثبت رویداد ممیزی برای عملیات ادمین' })
  recordAudit(
    @CurrentUser('id') actor: string,
    @Body() dto: RecordClientAuditDto,
  ) {
    return this.consoleService.logClientAction(actor, dto);
  }
}
