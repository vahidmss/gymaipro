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
  typ?: 'access' | 'refresh';
  jti?: string;
  familyId?: string;
  purpose?: string;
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
      secretOrKey: configService.getOrThrow<string>('JWT_SECRET'),
    });
  }

  async validate(payload: JwtPayload) {
    if (!payload.sub || !payload.phone || !payload.role || payload.purpose === 'registration') {
      throw new UnauthorizedException('توکن ورود نامعتبر است');
    }
    if (payload.typ && payload.typ !== 'access') {
      throw new UnauthorizedException('نوع توکن ورود نامعتبر است');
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
