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
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Public } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import {
  AddCertificateDto,
  RespondTrainerRequestDto,
  TrainerReviewDto,
  UpdateTrainerProfileDto,
} from './dto/trainers.dto';
import {
  AssignProgramTemplateDto,
  CreateCheckInDto,
  CreateClientNoteDto,
  CreateProgramTemplateDto,
  ReviewCheckInDto,
  UpdateClientNoteDto,
  UpdateProgramTemplateDto,
} from './dto/trainer-console.dto';
import { TrainerConsoleService } from './trainer-console.service';
import { TrainersService } from './trainers.service';

@ApiTags('Trainers & Coaching')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('trainers')
export class TrainersController {
  constructor(
    private readonly trainersService: TrainersService,
    private readonly consoleService: TrainerConsoleService,
  ) {}

  @Get('my/check-ins')
  @ApiOperation({ summary: 'دریافت چک‌این‌های هفتگی و بازخورد مربی برای ورزشکار' })
  @ApiQuery({ name: 'trainerId', required: false })
  async getMyAthleteCheckIns(
    @CurrentUser('id') athleteId: string,
    @Query('trainerId') trainerId?: string,
  ) {
    return this.consoleService.getMyCheckInsAsAthlete(athleteId, trainerId);
  }

  @Public()
  @Get()
  @ApiOperation({ summary: 'دریافت لیست رتبه‌بندی شده مربیان' })
  @ApiQuery({ name: 'specialization', required: false })
  @ApiQuery({ name: 'search', required: false })
  @ApiQuery({
    name: 'sortBy',
    required: false,
    enum: ['rank', 'score', 'experience', 'price_low', 'price_high'],
  })
  @ApiQuery({ name: 'page', required: false })
  @ApiQuery({ name: 'limit', required: false })
  async getTrainers(
    @Query('specialization') specialization?: string,
    @Query('search') search?: string,
    @Query('sortBy') sortBy?: any,
    @Query('page') page?: number,
    @Query('limit') limit?: number,
  ) {
    return this.trainersService.getRankedTrainers({
      specialization,
      search,
      sortBy,
      page,
      limit,
    });
  }

  // ── Trainer Executive Console & CRM (MUST stay above @Get(':id')) ──────────

  @Get('console/summary')
  @ApiOperation({ summary: 'داشبورد اجرایی یکپارچه مربی (شاخص‌ها، کارتابل، رادار حفظ شاگرد)' })
  async getConsoleSummary(@CurrentUser('id') trainerId: string) {
    return this.consoleService.getDashboardSummary(trainerId);
  }

  @Get('console/clients')
  @ApiOperation({ summary: 'فهرست غنی‌شده شاگردان مربی با فیلتر و پایش ۷ روزه' })
  async getConsoleClients(
    @CurrentUser('id') trainerId: string,
    @Query('search') search?: string,
    @Query('segment') segment?: string,
  ) {
    return this.consoleService.getClients(trainerId, { search, segment });
  }

  @Get('console/clients/:athleteId/overview')
  @ApiOperation({ summary: 'پرونده ۳۶۰ درجه شاگرد شامل پایبندی، روند وزن، برنامه‌ها و یادداشت‌ها' })
  async getClientOverview(
    @CurrentUser('id') trainerId: string,
    @Param('athleteId') athleteId: string,
  ) {
    return this.consoleService.getClientOverview(trainerId, athleteId);
  }

  @Post('console/clients/:athleteId/notes')
  @ApiOperation({ summary: 'ثبت یادداشت خصوصی مربی برای شاگرد' })
  async createClientNote(
    @CurrentUser('id') trainerId: string,
    @Param('athleteId') athleteId: string,
    @Body() dto: CreateClientNoteDto,
  ) {
    return this.consoleService.createClientNote(trainerId, athleteId, dto);
  }

  @Patch('console/notes/:noteId')
  @ApiOperation({ summary: 'ویرایش یا پین کردن یادداشت خصوصی مربی' })
  async updateClientNote(
    @CurrentUser('id') trainerId: string,
    @Param('noteId') noteId: string,
    @Body() dto: UpdateClientNoteDto,
  ) {
    return this.consoleService.updateClientNote(trainerId, noteId, dto);
  }

  @Delete('console/notes/:noteId')
  @ApiOperation({ summary: 'حذف یادداشت خصوصی مربی' })
  async deleteClientNote(
    @CurrentUser('id') trainerId: string,
    @Param('noteId') noteId: string,
  ) {
    return this.consoleService.deleteClientNote(trainerId, noteId);
  }

  @Get('console/check-ins')
  @ApiOperation({ summary: 'صف چک‌این‌های هفتگی شاگردان' })
  async getConsoleCheckIns(
    @CurrentUser('id') trainerId: string,
    @Query('status') status?: string,
  ) {
    return this.consoleService.getCheckIns(trainerId, status);
  }

  @Post('console/clients/:athleteId/check-ins')
  @ApiOperation({ summary: 'ثبت چک‌این برای شاگرد توسط مربی' })
  async createCheckInAsTrainer(
    @CurrentUser('id') trainerId: string,
    @Param('athleteId') athleteId: string,
    @Body() dto: CreateCheckInDto,
  ) {
    return this.consoleService.createCheckInAsTrainer(trainerId, athleteId, dto);
  }

  @Patch('console/check-ins/:checkInId/review')
  @ApiOperation({ summary: 'بررسی و ثبت بازخورد مربی روی چک‌این' })
  async reviewCheckIn(
    @CurrentUser('id') trainerId: string,
    @Param('checkInId') checkInId: string,
    @Body() dto: ReviewCheckInDto,
  ) {
    return this.consoleService.reviewCheckIn(trainerId, checkInId, dto);
  }

  @Get('console/templates')
  @ApiOperation({ summary: 'بانک قالب‌های برنامه تمرینی و غذایی مربی' })
  async getTemplates(
    @CurrentUser('id') trainerId: string,
    @Query('kind') kind?: string,
  ) {
    return this.consoleService.getTemplates(trainerId, kind);
  }

  @Post('console/templates')
  @ApiOperation({ summary: 'ایجاد قالب برنامه جدید' })
  async createTemplate(
    @CurrentUser('id') trainerId: string,
    @Body() dto: CreateProgramTemplateDto,
  ) {
    return this.consoleService.createTemplate(trainerId, dto);
  }

  @Patch('console/templates/:templateId')
  @ApiOperation({ summary: 'ویرایش قالب برنامه' })
  async updateTemplate(
    @CurrentUser('id') trainerId: string,
    @Param('templateId') templateId: string,
    @Body() dto: UpdateProgramTemplateDto,
  ) {
    return this.consoleService.updateTemplate(trainerId, templateId, dto);
  }

  @Delete('console/templates/:templateId')
  @ApiOperation({ summary: 'حذف قالب برنامه' })
  async deleteTemplate(
    @CurrentUser('id') trainerId: string,
    @Param('templateId') templateId: string,
  ) {
    return this.consoleService.deleteTemplate(trainerId, templateId);
  }

  @Post('console/templates/:templateId/assign')
  @ApiOperation({ summary: 'تخصیص یک‌کلیکی قالب برنامه به شاگرد فعال' })
  async assignTemplate(
    @CurrentUser('id') trainerId: string,
    @Param('templateId') templateId: string,
    @Body() dto: AssignProgramTemplateDto,
  ) {
    return this.consoleService.assignTemplate(trainerId, templateId, dto);
  }

  @Get('console/orders')
  @ApiOperation({ summary: 'کارتابل یکپارچه سفارش‌ها و درخواست‌های مربی بدون N+1' })
  async getOrdersDesk(
    @CurrentUser('id') trainerId: string,
    @Query('filter') filter?: string,
  ) {
    return this.consoleService.getOrdersDesk(trainerId, filter);
  }

  @Get('console/ledger')
  @ApiOperation({ summary: 'دفتر کل تراکنش‌های مالی مربی' })
  async getLedger(
    @CurrentUser('id') trainerId: string,
    @Query('limit') limit?: number,
    @Query('offset') offset?: number,
  ) {
    return this.consoleService.getLedger(trainerId, limit, offset);
  }

  @Get('console/reviews')
  @ApiOperation({ summary: 'نظرات و توزیع امتیازات شاگردان مربی جاری' })
  async getMyReviews(@CurrentUser('id') trainerId: string) {
    return this.consoleService.getMyReviews(trainerId);
  }

  @Get('my/clients')
  @ApiOperation({ summary: 'دریافت لیست شاگردان مربی جاری' })
  async getMyClients(@CurrentUser('id') trainerId: string) {
    return this.trainersService.getMyClients(trainerId);
  }

  @Get('my/trainers')
  @ApiOperation({ summary: 'دریافت لیست مربیان ورزشکار جاری' })
  async getMyTrainers(@CurrentUser('id') athleteId: string) {
    return this.trainersService.getMyTrainers(athleteId);
  }

  // ── Public Detail & Standard Endpoints ─────────────────────────────────────

  @Public()
  @Get(':id')
  @ApiOperation({ summary: 'دریافت جزئیات کامل پروفایل مربی و مدارک و نظرات' })
  async getTrainerDetail(@Param('id') id: string) {
    return this.trainersService.getTrainerDetail(id);
  }

  @Patch('profile')
  @ApiOperation({ summary: 'ویرایش تعرفه‌ها و بیوگرافی مربی' })
  async updateTrainerProfile(
    @CurrentUser('id') userId: string,
    @Body() dto: UpdateTrainerProfileDto,
  ) {
    return this.trainersService.updateTrainerProfile(userId, dto);
  }

  @Post('certificates')
  @ApiOperation({ summary: 'ارسال مدرک و گواهینامه مربیگری' })
  async addCertificate(
    @CurrentUser('id') userId: string,
    @Body() dto: AddCertificateDto,
  ) {
    return this.trainersService.addCertificate(userId, dto);
  }

  @Post(':id/request')
  @ApiOperation({ summary: 'ارسال درخواست شاگردی به مربی' })
  async requestTrainer(
    @CurrentUser('id') athleteId: string,
    @Param('id') trainerId: string,
  ) {
    return this.trainersService.requestTrainer(athleteId, trainerId);
  }

  @Post('requests/:athleteId/respond')
  @ApiOperation({ summary: 'تایید یا رد درخواست شاگرد توسط مربی' })
  async respondToRequest(
    @CurrentUser('id') trainerId: string,
    @Param('athleteId') athleteId: string,
    @Body() dto: RespondTrainerRequestDto,
  ) {
    return this.trainersService.respondToRequest(trainerId, athleteId, dto.status);
  }

  @Post(':id/reviews')
  @ApiOperation({ summary: 'ثبت نظر و امتیاز برای مربی' })
  async reviewTrainer(
    @CurrentUser('id') athleteId: string,
    @Param('id') trainerId: string,
    @Body() dto: TrainerReviewDto,
  ) {
    return this.trainersService.reviewTrainer(athleteId, trainerId, dto);
  }

  @Post(':trainerId/check-ins')
  @ApiOperation({ summary: 'ثبت چک‌این هفتگی توسط ورزشکار برای مربی' })
  async submitAthleteCheckIn(
    @CurrentUser('id') athleteId: string,
    @Param('trainerId') trainerId: string,
    @Body() dto: CreateCheckInDto,
  ) {
    return this.consoleService.createCheckInAsAthlete(athleteId, trainerId, dto);
  }
}
