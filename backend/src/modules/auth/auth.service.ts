import {
  BadRequestException,
  ConflictException,
  HttpException,
  HttpStatus,
  Injectable,
  Logger,
  UnauthorizedException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { createHash, randomInt, randomUUID } from 'crypto';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { Role } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service';
import { SmsService } from '../sms/sms.service';
import { RegisterDto, SendOtpDto, VerifyOtpDto } from './dto/auth.dto';
import { JwtPayload } from './jwt.strategy';
import {
  isLocalConsoleOtpEnabled,
  isLocalDebugAccount,
  localDebugAccountsEnabled,
} from './debug-accounts';

const MAX_OTP_FAILED_ATTEMPTS = 5;
const OTP_LOCKOUT_MS = 5 * 60 * 1000;
const REFRESH_SESSION_KIND = 'auth_refresh_session';

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);
  private readonly otpFailures = new Map<string, { count: number; lockedUntil?: number }>();

  constructor(
    private prisma: PrismaService,
    private jwtService: JwtService,
    private configService: ConfigService,
    private smsService: SmsService,
  ) {}

  private hashTokenId(value: string): string {
    return createHash('sha256').update(value).digest('hex');
  }

  private getJwtSecret(): string {
    const secret = String(this.configService.get('JWT_SECRET') || '').trim();
    if (!secret) {
      throw new Error('JWT_SECRET is not configured');
    }
    return secret;
  }

  private getRefreshSecret(): string {
    const secret = String(this.configService.get('JWT_REFRESH_SECRET') || '').trim();
    if (!secret) {
      throw new Error('JWT_REFRESH_SECRET is not configured');
    }
    return secret;
  }

  private sanitizeUser<T extends Record<string, any> | null | undefined>(user: T): T {
    if (!user || typeof user !== 'object') return user;
    const { passwordHash: _ignored, ...safe } = user as Record<string, any>;
    return safe as T;
  }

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

  developmentStatus() {
    return { debugAccountsEnabled: localDebugAccountsEnabled(this.configService) };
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

    const isDebugFixture = isLocalDebugAccount(this.configService, account);

    if (recentOtp && !isDebugFixture) {
      throw new BadRequestException('لطفاً قبل از ارسال مجدد کد، ۶۰ ثانیه صبر کنید');
    }

    // Invalidate any prior unused OTPs for this phone so only the latest code is active.
    if (typeof this.prisma.otpCode.updateMany === 'function') {
      await this.prisma.otpCode.updateMany({
        where: { phone, isUsed: false },
        data: { isUsed: true },
      });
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

    // Never send real SMS to local debug fixture numbers (09129999001..009).
    let sent = true;
    if (isDebugFixture) {
      this.logger.log(
        `[LOCAL DEBUG OTP] Simulated OTP for ${account!.username} (no real SMS sent).`,
      );
    } else {
      sent = await this.smsService.sendOtp(phone, code);
    }
    if (!sent) {
      await this.prisma.otpCode.update({ where: { id: otp.id }, data: { isUsed: true } });
      throw new ServiceUnavailableException('ارسال پیامک ناموفق بود؛ دوباره تلاش کنید');
    }

    // Reset failed OTP attempts once a fresh code has been sent.
    this.otpFailures.delete(phone);

    // Fail-closed: expose devCode only for verified local debug fixtures,
    // or in strict local console-only /GymAI development mode.
    const allowDevCode = isDebugFixture || isLocalConsoleOtpEnabled(this.configService);

    return {
      message: 'کد تایید با موفقیت ارسال شد',
      expiresInSeconds: 120,
      devCode: allowDevCode ? code : undefined,
    };
  }

  /**
   * Verify OTP and return tokens or new user indicator.
   */
  async verifyOtp(dto: VerifyOtpDto) {
    const { phone, code } = dto;
    const now = Date.now();
    const failureState = this.otpFailures.get(phone);
    if (failureState?.lockedUntil && failureState.lockedUntil > now) {
      throw new HttpException(
        {
          statusCode: HttpStatus.TOO_MANY_REQUESTS,
          code: 'OTP_LOCKED',
          message: 'تعداد تلاش‌های ناموفق بیش از حد مجاز است؛ لطفاً چند دقیقه دیگر دوباره تلاش کنید.',
          error: 'Too Many Requests',
        },
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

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
      const nextCount = (failureState?.count ?? 0) + 1;
      if (nextCount >= MAX_OTP_FAILED_ATTEMPTS) {
        this.otpFailures.set(phone, { count: nextCount, lockedUntil: now + OTP_LOCKOUT_MS });
        if (typeof this.prisma.otpCode.updateMany === 'function') {
          await this.prisma.otpCode.updateMany({
            where: { phone, isUsed: false },
            data: { isUsed: true },
          });
        }
        throw new HttpException(
          {
            statusCode: HttpStatus.TOO_MANY_REQUESTS,
            code: 'OTP_LOCKED',
            message: 'کد تایید به دلیل تلاش‌های ناموفق متعدد منقضی شد؛ لطفاً کد جدید درخواست کنید.',
            error: 'Too Many Requests',
          },
          HttpStatus.TOO_MANY_REQUESTS,
        );
      }
      this.otpFailures.set(phone, { count: nextCount });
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
    this.otpFailures.delete(phone);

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

    // Create User, Profile, and Wallet in transaction (unifying Profile.id === User.id)
    const userRole = role === 'TRAINER' ? Role.TRAINER : Role.ATHLETE;
    const newUserId = randomUUID();

    const user = await this.prisma.$transaction(async (tx) => {
      const newUser = await tx.user.create({
        data: {
          id: newUserId,
          phone,
          username,
          role: userRole,
          profile: {
            create: {
              id: newUserId,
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
      user: this.sanitizeUser(fullUser),
    };
  }

  /**
   * Refresh access token with rotation and reuse detection.
   */
  async refreshToken(refreshToken: string) {
    try {
      const payload = this.jwtService.verify<JwtPayload>(refreshToken, {
        secret: this.getRefreshSecret(),
      });

      if (payload.typ && payload.typ !== 'refresh') {
        throw new UnauthorizedException('نوع رفرش توکن نامعتبر است');
      }
      if (!payload.sub) {
        throw new UnauthorizedException('رفرش توکن نامعتبر است');
      }

      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
      });

      if (!user || !user.isActive || user.isBanned || user.isSystem) {
        throw new UnauthorizedException('دسترسی غیرمجاز است');
      }

      const familyId = payload.familyId || randomUUID();
      if (payload.jti && this.prisma.clientDocument?.findFirst) {
        const jtiHash = this.hashTokenId(payload.jti);
        const existing = await this.prisma.clientDocument.findFirst({
          where: { kind: REFRESH_SESSION_KIND, userId: user.id, key: jtiHash },
        });
        if (!existing) {
          throw new UnauthorizedException('نشست ورود نامعتبر یا باطل شده است');
        }
        const data = (existing.data || {}) as Record<string, any>;
        if (data.revokedAt) {
          // Reuse detection: revoke entire token family
          await this.revokeFamily(user.id, String(data.familyId || familyId));
          throw new UnauthorizedException('استفاده مجدد از رفرش توکن منقضی‌شده تشخیص داده شد');
        }
        await this.prisma.clientDocument.update({
          where: { id: existing.id },
          data: { data: { ...data, revokedAt: new Date().toISOString(), rotated: true } },
        });
      }

      return await this.generateTokens(user, familyId);
    } catch (err) {
      if (err instanceof UnauthorizedException) throw err;
      throw new UnauthorizedException('رفرش توکن نامعتبر یا منقضی شده است');
    }
  }

  /**
   * Revoke current refresh token session (or all if token not provided).
   */
  async logout(userId: string, refreshToken?: string): Promise<{ success: boolean }> {
    if (!this.prisma.clientDocument?.findMany) {
      return { success: true };
    }
    if (refreshToken) {
      try {
        const payload = this.jwtService.verify<JwtPayload>(refreshToken, {
          secret: this.getRefreshSecret(),
          ignoreExpiration: true,
        });
        if (payload.sub === userId && payload.familyId) {
          await this.revokeFamily(userId, payload.familyId);
          return { success: true };
        }
        if (payload.sub === userId && payload.jti) {
          const jtiHash = this.hashTokenId(payload.jti);
          const row = await this.prisma.clientDocument.findFirst({
            where: { kind: REFRESH_SESSION_KIND, userId, key: jtiHash },
          });
          if (row) {
            const data = (row.data || {}) as Record<string, any>;
            await this.prisma.clientDocument.update({
              where: { id: row.id },
              data: { data: { ...data, revokedAt: new Date().toISOString() } },
            });
          }
          return { success: true };
        }
      } catch {
        // Fall through to revoking active sessions if token malformed
      }
    }
    return this.logoutAll(userId);
  }

  /**
   * Revoke all active refresh token sessions for a user.
   */
  async logoutAll(userId: string): Promise<{ success: boolean }> {
    if (!this.prisma.clientDocument?.findMany) {
      return { success: true };
    }
    const rows = await this.prisma.clientDocument.findMany({
      where: { kind: REFRESH_SESSION_KIND, userId },
      take: 100,
    });
    const nowIso = new Date().toISOString();
    for (const row of rows) {
      const data = (row.data || {}) as Record<string, any>;
      if (!data.revokedAt) {
        await this.prisma.clientDocument.update({
          where: { id: row.id },
          data: { data: { ...data, revokedAt: nowIso } },
        });
      }
    }
    return { success: true };
  }

  private async revokeFamily(userId: string, familyId: string): Promise<void> {
    if (!this.prisma.clientDocument?.findMany) return;
    const rows = await this.prisma.clientDocument.findMany({
      where: { kind: REFRESH_SESSION_KIND, userId },
      take: 100,
    });
    const nowIso = new Date().toISOString();
    for (const row of rows) {
      const data = (row.data || {}) as Record<string, any>;
      if (data.familyId === familyId && !data.revokedAt) {
        await this.prisma.clientDocument.update({
          where: { id: row.id },
          data: { data: { ...data, revokedAt: nowIso } },
        });
      }
    }
  }

  /**
   * Helper to generate JWT access & refresh tokens.
   */
  private async generateTokens(
    user: { id: string; phone: string; role: Role; username?: string | null },
    familyId: string = randomUUID(),
  ) {
    const accessPayload: JwtPayload = {
      sub: user.id,
      phone: user.phone,
      role: user.role,
      username: user.username || undefined,
      typ: 'access',
      jti: randomUUID(),
    };

    const refreshJti = randomUUID();
    const refreshPayload: JwtPayload = {
      sub: user.id,
      phone: user.phone,
      role: user.role,
      username: user.username || undefined,
      typ: 'refresh',
      jti: refreshJti,
      familyId,
    };

    const accessToken = this.jwtService.sign(accessPayload, {
      secret: this.getJwtSecret(),
      expiresIn: this.configService.get('JWT_EXPIRES_IN', '15m'),
    });

    const refreshToken = this.jwtService.sign(refreshPayload, {
      secret: this.getRefreshSecret(),
      expiresIn: this.configService.get('JWT_REFRESH_EXPIRES_IN', '30d'),
    });

    if (this.prisma.clientDocument?.create) {
      await this.prisma.clientDocument.create({
        data: {
          kind: REFRESH_SESSION_KIND,
          userId: user.id,
          key: this.hashTokenId(refreshJti),
          data: {
            familyId,
            issuedAt: new Date().toISOString(),
            revokedAt: null,
          },
        },
      });
    }

    return {
      accessToken,
      refreshToken,
    };
  }
}
