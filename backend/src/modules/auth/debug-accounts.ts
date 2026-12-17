// Local fixtures only. Never used to assign roles during registration/login.
export const DEBUG_ACCOUNTS = [
  { suffix: 1, phone: '09129999001', username: 'debug_athlete', role: 'ATHLETE', label: 'ورزشکار آزمایشی ۱' },
  { suffix: 4, phone: '09129999004', username: 'debug_athlete_2', role: 'ATHLETE', label: 'ورزشکار آزمایشی ۲' },
  { suffix: 5, phone: '09129999005', username: 'debug_athlete_3', role: 'ATHLETE', label: 'ورزشکار آزمایشی ۳' },
  { suffix: 6, phone: '09129999006', username: 'debug_athlete_4', role: 'ATHLETE', label: 'ورزشکار آزمایشی ۴' },
  { suffix: 2, phone: '09129999002', username: 'debug_trainer', role: 'TRAINER', label: 'مربی آزمایشی ۱' },
  { suffix: 7, phone: '09129999007', username: 'debug_trainer_2', role: 'TRAINER', label: 'مربی آزمایشی ۲' },
  { suffix: 8, phone: '09129999008', username: 'debug_trainer_3', role: 'TRAINER', label: 'مربی آزمایشی ۳' },
  { suffix: 9, phone: '09129999009', username: 'debug_trainer_4', role: 'TRAINER', label: 'مربی آزمایشی ۴' },
  { suffix: 3, phone: '09129999003', username: 'debug_admin', role: 'ADMIN', label: 'ادمین آزمایشی' },
].map(account => ({ ...account, id: `d3b60000-0000-4000-8000-${String(account.suffix).padStart(12, '0')}` }));

type Config = { get: (key: string, fallback?: string) => any };
const LOOPBACK_HOSTS = new Set(['127.0.0.1', 'localhost', '::1', '[::1]', '::ffff:127.0.0.1']);

function isLocalCallbackOrEmpty(raw: unknown): boolean {
  const value = String(raw || '').trim();
  if (!value) return true;
  try {
    const parsed = new URL(value);
    return LOOPBACK_HOSTS.has(parsed.hostname);
  } catch {
    return false;
  }
}

export function isLoopbackAddress(raw: unknown): boolean {
  const value = String(raw || '').trim().toLowerCase();
  return LOOPBACK_HOSTS.has(value);
}

export function isDebugAccountPhone(phone: unknown): boolean {
  const value = String(phone || '').trim();
  return DEBUG_ACCOUNTS.some((account) => account.phone === value);
}

/**
 * Enables 1-click debug login for the 9 fixed DEBUG_ACCOUNTS when running the
 * backend locally in development mode on a loopback interface against either:
 *   1. The local Postgres database (`/GymAI`), or
 *   2. The server database reached via the local SSH tunnel (`127.0.0.1:5433/gymaipro`).
 *
 * Strictly fail-closed on production (`NODE_ENV !== 'development'`), non-loopback
 * HOST/DB, or direct port-5432 `/gymaipro` (VPS production database).
 */
export function localDebugAccountsEnabled(config: Config): boolean {
  try {
    if (config.get('NODE_ENV') !== 'development') return false;
    const host = String(config.get('HOST', '127.0.0.1') || '127.0.0.1').trim();
    if (!['127.0.0.1', 'localhost', '::1'].includes(host)) return false;

    const database = new URL(config.get('DATABASE_URL') || '');
    if (!['127.0.0.1', 'localhost', '[::1]'].includes(database.hostname)) return false;

    const dbName = decodeURIComponent(database.pathname);
    if (dbName === '/GymAI') return true;
    if (dbName === '/gymaipro' && database.port === '5433') return true;
    return false;
  } catch {
    return false;
  }
}

/**
 * Strict local console OTP mode for arbitrary (non-fixture) phone numbers.
 * Never exposes `devCode` for real user accounts when connected to the server
 * database or when real SMS/payment credentials are active.
 */
export function isLocalConsoleOtpEnabled(config: Config): boolean {
  try {
    if (!localDebugAccountsEnabled(config)) return false;
    if (config.get('SMS_TRANSPORT') !== 'console') return false;
    const database = new URL(config.get('DATABASE_URL') || '');
    if (decodeURIComponent(database.pathname) !== '/GymAI') return false;

    const hasProdMarkers =
      Boolean(String(config.get('CORS_ORIGINS') || '').trim()) ||
      String(config.get('PAYMENTS_ENABLED') || '').trim().toLowerCase() === 'true' ||
      Boolean(String(config.get('SMS_API_USERNAME') || '').trim()) ||
      !isLocalCallbackOrEmpty(config.get('ZIBAL_CALLBACK_URL'));
    return !hasProdMarkers;
  } catch {
    return false;
  }
}

export function isLocalDebugAccount(config: Config, user: any): boolean {
  return localDebugAccountsEnabled(config) && !!user && !user.isSystem &&
    DEBUG_ACCOUNTS.some(account => account.id === user.id && account.phone === user.phone &&
      account.username === user.username && account.role === user.role);
}
