import { Body, Controller, Get, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RecordWeightDto, UpdateProfileDto } from './dto/users.dto';
import { UsersService } from './users.service';

@ApiTags('Users & Profile')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('users')
export class UsersController {
  constructor(private readonly usersService: UsersService) {}

  @Get('me')
  @ApiOperation({ summary: 'دریافت پروفایل کاربر جاری' })
  async getMe(@CurrentUser('id') userId: string) {
    return this.usersService.getMe(userId);
  }

  @Patch('profile')
  @ApiOperation({ summary: 'ویرایش اطلاعات پروفایل' })
  async updateProfile(
    @CurrentUser('id') userId: string,
    @Body() dto: UpdateProfileDto,
  ) {
    return this.usersService.updateProfile(userId, dto);
  }

  @Post('weight')
  @ApiOperation({ summary: 'ثبت رکورد وزن جدید و محاسبه خودکار BMI, BMR, TDEE' })
  async recordWeight(
    @CurrentUser('id') userId: string,
    @Body() dto: RecordWeightDto,
  ) {
    return this.usersService.recordWeight(userId, dto);
  }

  @Get('weight-history')
  @ApiOperation({ summary: 'دریافت تاریخچه وزن برای رسم نمودار' })
  async getWeightHistory(@CurrentUser('id') userId: string) {
    return this.usersService.getWeightHistory(userId);
  }

  @Get('search')
  @ApiOperation({ summary: 'جستجوی کاربران' })
  async searchUsers(
    @CurrentUser('id') userId: string,
    @Query('q') query: string,
  ) {
    return this.usersService.searchUsers(query, userId);
  }
}
