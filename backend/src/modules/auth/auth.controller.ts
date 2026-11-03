import { Body, Controller, Get, Post, Query } from '@nestjs/common';
import { ApiOperation, ApiResponse, ApiTags } from '@nestjs/swagger';
import { Public } from '../../common/decorators/roles.decorator';
import { AuthService } from './auth.service';
import { RefreshTokenDto, RegisterDto, SendOtpDto, VerifyOtpDto } from './dto/auth.dto';

@ApiTags('Authentication')
@Controller('auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Public()
  @Get('check-user')
  @ApiOperation({ summary: 'بررسی وجود شماره تلفن در سیستم' })
  async checkUser(@Query('phone') phone: string) {
    return this.authService.checkUserExists(phone);
  }

  @Public()
  @Get('check-username')
  @ApiOperation({ summary: 'بررسی یکتایی نام کاربری' })
  async checkUsername(@Query('username') username: string) {
    return this.authService.checkUsernameUnique(username);
  }

  @Public()
  @Post('send-otp')
  @ApiOperation({ summary: 'ارسال کد تایید پیامکی (OTP)' })
  @ApiResponse({ status: 200, description: 'کد با موفقیت ارسال شد' })
  async sendOtp(@Body() dto: SendOtpDto) {
    return this.authService.sendOtp(dto);
  }

  @Public()
  @Post('verify-otp')
  @ApiOperation({ summary: 'تایید کد پیامکی و ورود به اپلیکیشن' })
  async verifyOtp(@Body() dto: VerifyOtpDto) {
    return this.authService.verifyOtp(dto);
  }

  @Public()
  @Post('register')
  @ApiOperation({ summary: 'تکمیل ثبت‌نام کاربر جدید' })
  async register(@Body() dto: RegisterDto) {
    return this.authService.register(dto);
  }

  @Public()
  @Post('refresh')
  @ApiOperation({ summary: 'دریافت توکن دسترسی جدید با رفرش توکن' })
  async refreshToken(@Body() dto: RefreshTokenDto) {
    return this.authService.refreshToken(dto.refreshToken);
  }
}
