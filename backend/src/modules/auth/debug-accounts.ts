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
function isLocalCallbackOrEmpty(raw: unknown): boolean {
  const value = String(raw || '').trim();
  if (!value) return true;
  try {
    const parsed = new URL(value);
    return ['127.0.0.1', 'localhost', '[::1]'].includes(parsed.hostname);
  } catch {
    return false;
  }
}

export function localDebugAccountsEnabled(config: Config): boolean {
  try {
    const database = new URL(config.get('DATABASE_URL') || '');
    const hasProdMarkers =
      Boolean(String(config.get('CORS_ORIGINS') || '').trim()) ||
      String(config.get('PAYMENTS_ENABLED') || '').trim().toLowerCase() === 'true' ||
      Boolean(String(config.get('SMS_API_USERNAME') || '').trim()) ||
      !isLocalCallbackOrEmpty(config.get('ZIBAL_CALLBACK_URL'));
    if (hasProdMarkers) return false;

    return config.get('NODE_ENV') === 'development' &&
      config.get('SMS_TRANSPORT') === 'console' &&
      ['127.0.0.1', 'localhost', '::1'].includes(config.get('HOST', '127.0.0.1')) &&
      ['127.0.0.1', 'localhost', '[::1]'].includes(database.hostname) &&
      decodeURIComponent(database.pathname) === '/GymAI';
  } catch { return false; }
}

export function isLocalDebugAccount(config: Config, user: any): boolean {
  return localDebugAccountsEnabled(config) && !!user && !user.isSystem &&
    DEBUG_ACCOUNTS.some(account => account.id === user.id && account.phone === user.phone &&
      account.username === user.username && account.role === user.role);
}
