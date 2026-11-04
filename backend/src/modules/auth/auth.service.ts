import {
  BadRequestException,
  ConflictException,
  Injectable,
  Logger,
  NotFoundException,
  UnauthorizedException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { randomInt } from 'crypto';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { Role } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service';
import { SmsService } from '../sms/sms.service';
import { RegisterDto, SendOtpDto, VerifyOtpDto } from './dto/auth.dto';
import { JwtPayload } from './jwt.strategy';

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);

  constructor(
    private prisma: PrismaService,
    private jwtService: JwtService,
    private configService: ConfigService,
    private smsService: SmsService,
  ) {}

  /**
   * Check if a phone number is registered.
   */
  async checkUserExists(phone: string): Promise<{ exists: boolean }> {
    const user = await this.prisma.user.findUnique({
      where: { phone },
      select: { id: true },
    });
    return { exists: !!user };
  }

  /**
   * Check if a username is available.
   */
  async checkUsernameUnique(username: string): Promise<{ isUnique: boolean }> {
    const user = await this.prisma.user.findUnique({
      where: { username },
      select: { id: true },
    });
    return { isUnique: !user };
  }

  /**
   * Send OTP code via Payamito SMS.
   */
  async sendOtp(dto: SendOtpDto): Promise<{ message: string; expiresInSeconds: number; devCode?: string }> {
    const { phone } = dto;

    const account = await this.prisma.user.findUnique({ where: { phone } });
    if (account?.isSystem) throw new BadRequestException('این حساب سیستمی است');

    // Check rate limit: if an active code was created in last 60 seconds
    const recentOtp = await this.prisma.otpCode.findFirst({
      where: {
        phone,
        createdAt: { gte: new Date(Date.now() - 60 * 1000) },
      },
    });

    if (recentOtp) {
      throw new BadRequestException('لطفاً قبل از ارسال مجدد کد، ۶۰ ثانیه صبر کنید');
    }

    // Match the six-digit code accepted by both Flutter OTP screens.
    const code = randomInt(100000, 1000000).toString();
    const expiresAt = new Date(Date.now() + 2 * 60 * 1000); // 2 minutes

    // Store in DB
    const otp = await this.prisma.otpCode.create({
      data: {
        phone,
        code,
        expiresAt,
      },
    });

    // Send SMS via Payamito
    const sent = await this.smsService.sendOtp(phone, code);
    if (!sent) {
      await this.prisma.otpCode.update({ where: { id: otp.id }, data: { isUsed: true } });
      throw new ServiceUnavailableException('ارسال پیامک ناموفق بود؛ دوباره تلاش کنید');
    }

    const isDev = this.configService.get('NODE_ENV') !== 'production';

    return {
      message: 'کد تایید با موفقیت ارسال شد',
      expiresInSeconds: 120,
      devCode: isDev ? code : undefined,
    };
  }

  /**
   * Verify OTP and return tokens or new user indicator.
   */
  async verifyOtp(dto: VerifyOtpDto) {
    const { phone, code } = dto;

    // Validate OTP
    const validOtp = await this.prisma.otpCode.findFirst({
      where: {
        phone,
        code,
        isUsed: false,
        expiresAt: { gte: new Date() },
      },
      orderBy: { createdAt: 'desc' },
    });

    if (!validOtp) {
      throw new BadRequestException('کد تایید اشتباه است یا منقضی شده است');
    }

    // Only one concurrent verification may consume this code.
    const consumed = await this.prisma.otpCode.updateMany({
      where: { id: validOtp.id, isUsed: false, expiresAt: { gte: new Date() } },
      data: { isUsed: true },
    });
    if (consumed.count !== 1) {
      throw new BadRequestException('کد تایید قبلاً استفاده شده یا منقضی شده است');
    }

    // Check if user exists
    let user = await this.prisma.user.findUnique({
      where: { phone },
      include: {
        profile: true,
        wallet: true,
        trainerDetail: true,
      },
    });

    if (!user) {
      // New user flow: return indicator that user must complete registration
      const registerToken = this.jwtService.sign(
        { phone, purpose: 'registration' },
        { expiresIn: '15m' },
      );
      return {
        isNewUser: true,
        phone,
        registerToken,
      };
    }

    if (!user.isActive || user.isBanned || user.isSystem) {
      throw new UnauthorizedException('دسترسی این حساب مسدود است');
    }

    // Existing user: Generate tokens
    const tokens = await this.generateTokens(user);

    return {
      isNewUser: false,
      ...tokens,
      user: {
        id: user.id,
        phone: user.phone,
        username: user.username,
        role: user.role,
        profile: user.profile,
        wallet: user.wallet,
        trainerDetail: user.trainerDetail,
      },
    };
  }

  /**
   * Register a new user with profile and wallet.
   */
  async register(dto: RegisterDto) {
    const { phone, username, displayName, role = 'ATHLETE' } = dto;

    try {
      const verified = this.jwtService.verify(dto.registerToken);
      if (verified.purpose !== 'registration' || verified.phone !== phone) {
        throw new Error('Invalid registration proof');
      }
    } catch {
      throw new UnauthorizedException('ابتدا شماره تلفن را با کد پیامکی تایید کنید');
    }

    // Check unique username
    const existingUsername = await this.prisma.user.findUnique({
      where: { username },
    });
    if (existingUsername) {
      throw new ConflictException('این نام کاربری قبلاً انتخاب شده است');
    }

    // Check phone
    const existingPhone = await this.prisma.user.findUnique({
      where: { phone },
    });
    if (existingPhone) {
      throw new ConflictException('حسابی با این شماره تلفن وجود دارد');
    }

    // Create User, Profile, and Wallet in transaction
    const userRole = role === 'TRAINER' ? Role.TRAINER : Role.ATHLETE;

    const user = await this.prisma.$transaction(async (tx) => {
      const newUser = await tx.user.create({
        data: {
          phone,
          username,
          role: userRole,
          profile: {
            create: {
              displayName: displayName || username,
              points: 50, // Welcome bonus points
            },
          },
          wallet: {
            create: {
              balance: 0,
            },
          },
        },
        include: {
          profile: true,
          wallet: true,
        },
      });

      // If trainer, create trainer detail record
      if (userRole === Role.TRAINER) {
        await tx.trainerDetail.create({
          data: {
            userId: newUser.id,
          },
        });
      }

      return newUser;
    });

    const fullUser = await this.prisma.user.findUnique({
      where: { id: user.id },
      include: {
        profile: true,
        wallet: true,
        trainerDetail: true,
      },
    });

    const tokens = await this.generateTokens(fullUser!);

    return {
      ...tokens,
      user: fullUser,
    };
  }

  /**
   * Refresh access token.
   */
  async refreshToken(refreshToken: string) {
    try {
      const payload = this.jwtService.verify(refreshToken, {
        secret: this.configService.get('JWT_REFRESH_SECRET', 'gymaipro_ultra_secure_refresh_secret_key_2026'),
      });

      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
      });

      if (!user || !user.isActive || user.isBanned || user.isSystem) {
        throw new UnauthorizedException('دسترسی غیرمجاز است');
      }

      const newTokens = await this.generateTokens(user);
      return newTokens;
    } catch {
      throw new UnauthorizedException('رفرش توکن نامعتبر یا منقضی شده است');
    }
  }

  /**
   * Helper to generate JWT access & refresh tokens.
   */
  private async generateTokens(user: { id: string; phone: string; role: Role; username?: string | null }) {
    const payload: JwtPayload = {
      sub: user.id,
      phone: user.phone,
      role: user.role,
      username: user.username || undefined,
    };

    const accessToken = this.jwtService.sign(payload, {
      secret: this.configService.get('JWT_SECRET', 'gymaipro_ultra_secure_jwt_secret_token_key_2026'),
      expiresIn: this.configService.get('JWT_EXPIRES_IN', '7d'),
    });

    const refreshToken = this.jwtService.sign(payload, {
      secret: this.configService.get('JWT_REFRESH_SECRET', 'gymaipro_ultra_secure_refresh_secret_key_2026'),
      expiresIn: this.configService.get('JWT_REFRESH_EXPIRES_IN', '30d'),
    });

    return {
      accessToken,
      refreshToken,
    };
  }
}
