import {
  CanActivate,
  ExecutionContext,
  HttpException,
  HttpStatus,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';

export const RATE_LIMIT_KEY = 'rate_limit_rule';

export interface RateLimitRule {
  limit: number;
  windowSeconds: number;
  keyByBodyField?: string;
}

export const RateLimit = (
  limit: number,
  windowSeconds: number,
  keyByBodyField?: string,
) => SetMetadata(RATE_LIMIT_KEY, { limit, windowSeconds, keyByBodyField } satisfies RateLimitRule);

interface Bucket {
  timestamps: number[];
}

/**
 * Lightweight sliding-window rate limiter with bounded memory and pluggable design.
 * Protects auth/OTP, public endpoints, and API routes against brute-force and DoS bursts.
 */
@Injectable()
export class RateLimitGuard implements CanActivate {
  private readonly buckets = new Map<string, Bucket>();
  private readonly maxBuckets = 50_000;
  private readonly defaultRule: RateLimitRule = { limit: 120, windowSeconds: 60 };

  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    if (context.getType() !== 'http') return true;
    if (process.env.RATE_LIMIT_DISABLED === 'true') return true;

    const req = context.switchToHttp().getRequest();
    const res = context.switchToHttp().getResponse();
    const rule =
      this.reflector.getAllAndOverride<RateLimitRule>(RATE_LIMIT_KEY, [
        context.getHandler(),
        context.getClass(),
      ]) ?? this.defaultRule;

    const now = Date.now();
    const windowMs = rule.windowSeconds * 1000;
    const ip = this.extractClientIp(req);
    const routeKey = `${req.method}:${req.route?.path || req.path || 'unknown'}`;

    const keys = [`ip:${ip}:${routeKey}`];
    if (req.user?.id && typeof req.user.id === 'string') {
      keys.push(`uid:${req.user.id}:${routeKey}`);
    }
    if (rule.keyByBodyField && req.body && typeof req.body[rule.keyByBodyField] === 'string') {
      const target = String(req.body[rule.keyByBodyField]).trim().slice(0, 64);
      if (target) {
        keys.push(`field:${rule.keyByBodyField}:${target}:${routeKey}`);
      }
    }

    let minRemaining = rule.limit;
    for (const key of keys) {
      const result = this.consume(key, rule.limit, windowMs, now);
      minRemaining = Math.min(minRemaining, result.remaining);
      if (!result.allowed) {
        res.setHeader('Retry-After', String(result.retryAfterSeconds));
        res.setHeader('X-RateLimit-Limit', String(rule.limit));
        res.setHeader('X-RateLimit-Remaining', '0');
        throw new HttpException(
          {
            statusCode: HttpStatus.TOO_MANY_REQUESTS,
            code: 'RATE_LIMITED',
            message: 'تعداد درخواست‌ها بیش از حد مجاز است؛ لطفاً کمی بعد دوباره تلاش کنید.',
            error: 'Too Many Requests',
          },
          HttpStatus.TOO_MANY_REQUESTS,
        );
      }
    }

    res.setHeader('X-RateLimit-Limit', String(rule.limit));
    res.setHeader('X-RateLimit-Remaining', String(Math.max(0, minRemaining)));
    return true;
  }

  private extractClientIp(req: any): string {
    // Trust Express req.ip (derived securely via `trust proxy: 1` from Nginx), never spoofable raw X-Forwarded-For[0]
    if (typeof req.ip === 'string' && req.ip.trim()) {
      return req.ip.trim();
    }
    return String(req.socket?.remoteAddress || 'unknown');
  }

  private consume(key: string, limit: number, windowMs: number, now: number) {
    if (this.buckets.size >= this.maxBuckets && !this.buckets.has(key)) {
      const oldestKey = this.buckets.keys().next().value;
      if (oldestKey) this.buckets.delete(oldestKey);
    }

    const bucket = this.buckets.get(key) ?? { timestamps: [] };
    const cutoff = now - windowMs;
    bucket.timestamps = bucket.timestamps.filter((t) => t > cutoff);

    if (bucket.timestamps.length >= limit) {
      const oldest = bucket.timestamps[0] ?? now;
      const retryAfterSeconds = Math.max(1, Math.ceil((oldest + windowMs - now) / 1000));
      this.buckets.set(key, bucket);
      return { allowed: false, remaining: 0, retryAfterSeconds };
    }

    bucket.timestamps.push(now);
    this.buckets.set(key, bucket);
    return { allowed: true, remaining: limit - bucket.timestamps.length, retryAfterSeconds: 0 };
  }
}
