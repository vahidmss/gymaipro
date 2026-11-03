import {
  Body,
  Controller,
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
import { AddCertificateDto, TrainerReviewDto, UpdateTrainerProfileDto } from './dto/trainers.dto';
import { TrainersService } from './trainers.service';

@ApiTags('Trainers & Coaching')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('trainers')
export class TrainersController {
  constructor(private readonly trainersService: TrainersService) {}

  @Public()
  @Get()
  @ApiOperation({ summary: 'دریافت لیست رتبه‌بندی شده مربیان' })
  @ApiQuery({ name: 'specialization', required: false })
  @ApiQuery({ name: 'search', required: false })
  @ApiQuery({ name: 'sortBy', required: false, enum: ['rank', 'score', 'experience', 'price_low', 'price_high'] })
  @ApiQuery({ name: 'page', required: false })
  @ApiQuery({ name: 'limit', required: false })
  async getTrainers(
    @Query('specialization') specialization?: string,
    @Query('search') search?: string,
    @Query('sortBy') sortBy?: any,
    @Query('page') page?: number,
    @Query('limit') limit?: number,
  ) {
    return this.trainersService.getRankedTrainers({ specialization, search, sortBy, page, limit });
  }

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
    @Body('status') status: 'ACCEPTED' | 'REJECTED',
  ) {
    return this.trainersService.respondToRequest(trainerId, athleteId, status);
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

  @Post(':id/reviews')
  @ApiOperation({ summary: 'ثبت نظر و امتیاز برای مربی' })
  async reviewTrainer(
    @CurrentUser('id') athleteId: string,
    @Param('id') trainerId: string,
    @Body() dto: TrainerReviewDto,
  ) {
    return this.trainersService.reviewTrainer(athleteId, trainerId, dto);
  }
}
