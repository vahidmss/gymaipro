import { Body, Controller, Get, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiResponse, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Public } from '../../common/decorators/roles.decorator';
import { RateLimit } from '../../common/guards/rate-limit.guard';
import { AuthService } from './auth.service';
import { RefreshTokenDto, RegisterDto, SendOtpDto, VerifyOtpDto } from './dto/auth.dto';

@ApiTags('Authentication')
@Controller('auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Public()
  @RateLimit(30, 60)
  @Get('development-status')
  developmentStatus() {
    return this.authService.developmentStatus();
  }

  @Public()
  @RateLimit(20, 60)
  @Get('check-user')
  @ApiOperation({ summary: 'بررسی وجود شماره تلفن در سیستم' })
  async checkUser(@Query('phone') phone: string) {
    return this.authService.checkUserExists(phone);
  }

  @Public()
  @RateLimit(20, 60)
  @Get('check-username')
  @ApiOperation({ summary: 'بررسی یکتایی نام کاربری' })
  async checkUsername(@Query('username') username: string) {
    return this.authService.checkUsernameUnique(username);
  }

  @Public()
  @RateLimit(5, 60, 'phone')
  @Post('send-otp')
  @ApiOperation({ summary: 'ارسال کد تایید پیامکی (OTP)' })
  @ApiResponse({ status: 200, description: 'کد با موفقیت ارسال شد' })
  async sendOtp(@Body() dto: SendOtpDto) {
    return this.authService.sendOtp(dto);
  }

  @Public()
  @RateLimit(10, 300, 'phone')
  @Post('verify-otp')
  @ApiOperation({ summary: 'تایید کد پیامکی و ورود به اپلیکیشن' })
  async verifyOtp(@Body() dto: VerifyOtpDto) {
    return this.authService.verifyOtp(dto);
  }

  @Public()
  @RateLimit(5, 300, 'phone')
  @Post('register')
  @ApiOperation({ summary: 'تکمیل ثبت‌نام کاربر جدید' })
  async register(@Body() dto: RegisterDto) {
    return this.authService.register(dto);
  }

  @Public()
  @RateLimit(20, 60)
  @Post('refresh')
  @ApiOperation({ summary: 'دریافت توکن دسترسی جدید با رفرش توکن' })
  async refreshToken(@Body() dto: RefreshTokenDto) {
    return this.authService.refreshToken(dto.refreshToken);
  }

  @ApiBearerAuth()
  @Post('logout')
  @ApiOperation({ summary: 'خروج از حساب و ابطال رفرش توکن' })
  async logout(@CurrentUser('id') userId: string, @Body() body?: { refreshToken?: string }) {
    return this.authService.logout(userId, body?.refreshToken);
  }

  @ApiBearerAuth()
  @Post('logout-all')
  @ApiOperation({ summary: 'خروج از تمام دستگاه‌ها و ابطال تمام نشست‌ها' })
  async logoutAll(@CurrentUser('id') userId: string) {
    return this.authService.logoutAll(userId);
  }
}
