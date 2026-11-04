import { Injectable, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { PrismaService } from '../../prisma/prisma.service';

export interface JwtPayload {
  sub: string;
  phone: string;
  role: string;
  username?: string;
}

@Injectable()
export class JwtStrategy extends PassportStrategy(Strategy) {
  constructor(
    private configService: ConfigService,
    private prisma: PrismaService,
  ) {
    super({
      jwtFromRequest: ExtractJwt.fromAuthHeaderAsBearerToken(),
      ignoreExpiration: false,
      secretOrKey: configService.get<string>('JWT_SECRET', 'gymaipro_ultra_secure_jwt_secret_token_key_2026'),
    });
  }

  async validate(payload: JwtPayload) {
    if (!payload.sub || !payload.phone || !payload.role) {
      throw new UnauthorizedException('توکن ورود نامعتبر است');
    }
    const user = await this.prisma.user.findUnique({
      where: { id: payload.sub },
      include: {
        profile: true,
        wallet: true,
      },
    });

    if (!user || !user.isActive || user.isBanned || user.isSystem) {
      throw new UnauthorizedException('کاربر یافت نشد یا دسترسی مسدود است');
    }

    return user;
  }
}
