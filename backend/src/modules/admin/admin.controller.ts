import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Body, Controller, Get, Param, Patch, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { FinanceSessionGuard } from '../finance/finance-session.guard';
import { AdminService } from './admin.service';

@ApiTags('Admin Panel')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard, RolesGuard, FinanceSessionGuard)
@Roles(Role.ADMIN)
@Controller('admin')
export class AdminController {
  constructor(private readonly adminService: AdminService) {}

  @Get('stats')
  @ApiOperation({ summary: 'دریافت آمار کلی سامانه (تعداد کاربران، مربیان، تمرینات و...)' })
  async getStats() {
    return this.adminService.getDashboardStats();
  }

  @Get('certificates/pending')
  @ApiOperation({ summary: 'مشاهده مدارک مربیگری در انتظار بررسی و تایید' })
  async getPendingCertificates() {
    return this.adminService.getPendingCertificates();
  }

  @Patch('certificates/:id')
  @ApiOperation({ summary: 'تایید یا رد مدرک مربیگری' })
  async reviewCertificate(
    @Param('id') id: string,
    @Body('approve') approve: boolean,
    @CurrentUser('id') actor: string,
  ) {
    return this.adminService.reviewCertificate(id, approve, actor);
  }

  @Patch('users/:id/ban')
  @ApiOperation({ summary: 'مسدود یا رفع مسدودیت کاربر' })
  async toggleBan(@Param('id') userId: string, @CurrentUser('id') actor: string) {
    return this.adminService.toggleBanUser(userId, actor);
  }
}
