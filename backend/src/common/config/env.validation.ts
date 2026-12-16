const KNOWN_EXAMPLE_SECRETS = new Set([
  'gymaipro_ultra_secure_jwt_secret_token_key_2026',
  'gymaipro_ultra_secure_refresh_secret_key_2026',
  'changeme',
  'secret',
]);

const KNOWN_EXAMPLE_ZIBAL_MERCHANTS = new Set([
  'zibal',
  'sandbox',
  'test',
  'changeme',
  'your_merchant_id',
]);

export function validateEnv(config: Record<string, unknown>): Record<string, unknown> {
  const env = { ...config };
  const nodeEnv = String(env.NODE_ENV || 'development').trim().toLowerCase();
  const isProd = nodeEnv === 'production';

  const jwtSecret = String(env.JWT_SECRET || '').trim();
  const jwtRefreshSecret = String(env.JWT_REFRESH_SECRET || '').trim();

  if (!jwtSecret) {
    throw new Error('Missing required environment variable: JWT_SECRET');
  }
  if (!jwtRefreshSecret) {
    throw new Error('Missing required environment variable: JWT_REFRESH_SECRET');
  }
  if (jwtSecret === jwtRefreshSecret) {
    throw new Error('JWT_SECRET and JWT_REFRESH_SECRET must be distinct values');
  }

  if (isProd) {
    if (jwtSecret.length < 32 || KNOWN_EXAMPLE_SECRETS.has(jwtSecret)) {
      throw new Error('JWT_SECRET must be at least 32 characters and not use an example value in production');
    }
    if (jwtRefreshSecret.length < 32 || KNOWN_EXAMPLE_SECRETS.has(jwtRefreshSecret)) {
      throw new Error('JWT_REFRESH_SECRET must be at least 32 characters and not use an example value in production');
    }

    const corsOrigins = String(env.CORS_ORIGINS || '').trim();
    if (!corsOrigins) {
      throw new Error('CORS_ORIGINS must be configured in production');
    }

    const smsTransport = String(env.SMS_TRANSPORT || '').trim().toLowerCase();
    if (smsTransport === 'console') {
      throw new Error('SMS_TRANSPORT=console is forbidden in production');
    }

    const paymentsEnabled = String(env.PAYMENTS_ENABLED || 'false').trim().toLowerCase() === 'true';
    if (paymentsEnabled) {
      const merchant = String(env.ZIBAL_MERCHANT_ID || '').trim();
      const callbackUrl = String(env.ZIBAL_CALLBACK_URL || '').trim();
      if (!merchant || KNOWN_EXAMPLE_ZIBAL_MERCHANTS.has(merchant.toLowerCase())) {
        throw new Error('ZIBAL_MERCHANT_ID must be a live production merchant ID when PAYMENTS_ENABLED=true');
      }
      if (!callbackUrl.startsWith('https://')) {
        throw new Error('ZIBAL_CALLBACK_URL must use https:// when PAYMENTS_ENABLED=true in production');
      }
    }
  }

  return env;
}
