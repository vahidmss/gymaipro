require('ts-node/register/transpile-only');
require('reflect-metadata');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { JwtService } = require('@nestjs/jwt');
const { ConfigService } = require('@nestjs/config');
const { ValidationPipe } = require('@nestjs/common');
const { AuthService } = require('../src/modules/auth/auth.service');
const { RegisterDto } = require('../src/modules/auth/dto/auth.dto');
const { ClientService } = require('../src/modules/client/client.service');
const { PrismaService } = require('../src/prisma/prisma.service');
const { HealthController } = require('../src/health.controller');

const secret = 'local-test-only-secret-that-is-not-used-by-the-application';
const refreshSecret = 'local-test-only-refresh-secret-that-is-not-used-by-application';
const phone = '09123456789';
const localDevEnv = {
  NODE_ENV: 'development',
  SMS_TRANSPORT: 'console',
  HOST: '127.0.0.1',
  DATABASE_URL: 'postgresql://fixture:fixture@127.0.0.1:5432/GymAI',
  JWT_SECRET: secret,
  JWT_REFRESH_SECRET: refreshSecret,
};
function authFixture(overrides = {}, smsResult = true) {
  const stored = [];
  const prisma = {
    otpCode: {
      findFirst: async ({ where }) => stored.find((r) => r.phone === where.phone &&
        (!where.code || r.code === where.code) && (where.isUsed === undefined || r.isUsed === where.isUsed)),
      create: async ({ data }) => { const row = { id: `otp-${stored.length + 1}`, isUsed: false, ...data }; stored.push(row); return row; },
      update: async ({ data }) => Object.assign(stored[stored.length - 1], data),
      updateMany: async ({ where, data }) => {
        let count = 0;
        for (const row of stored) {
          if ((where.id ? row.id === where.id : row.phone === where.phone) && row.isUsed === where.isUsed) {
            Object.assign(row, data);
            count++;
          }
        }
        return { count };
      },
    },
    user: { findUnique: async () => null },
    ...overrides,
  };
  const jwt = new JwtService({ secret });
  return { service: new AuthService(prisma, jwt, new ConfigService(localDevEnv), { sendOtp: async () => smsResult }), jwt, stored, prisma };
}

test('registration DTO rejects missing verification proof and invalid phones', async () => {
  const pipe = new ValidationPipe({ whitelist: true, transform: true });
  await assert.rejects(pipe.transform({ phone, username: 'new_user' }, { type: 'body', metatype: RegisterDto }));
  await assert.rejects(pipe.transform({ phone: 'x', username: 'new_user', registerToken: 'x' }, { type: 'body', metatype: RegisterDto }));
  const dto = await pipe.transform({ phone, username: 'new_user', registerToken: 'token', displayName: 'نام', role: 'TRAINER' }, { type: 'body', metatype: RegisterDto });
  assert.equal(dto.displayName, 'نام');
  assert.equal(dto.role, 'TRAINER');
});

test('registration rejects invalid, expired, access-token and other-phone proofs before writing', async () => {
  const { service, jwt, prisma } = authFixture();
  prisma.user.findUnique = async () => assert.fail('Must not query user before validating phone proof');
  for (const token of [
    undefined, 'invalid',
    jwt.sign({ purpose: 'registration', phone: '09999999999' }),
    jwt.sign({ sub: 'user-1', phone, role: 'ATHLETE' }),
    jwt.sign({ purpose: 'registration', phone }, { expiresIn: -1 }),
  ]) {
    await assert.rejects(service.register({ phone, username: 'new_user', registerToken: token }), (e) => e.getStatus() === 401);
  }
});

test('OTP is six digits and exactly one concurrent verification can consume it', async () => {
  const { service } = authFixture();
  const sent = await service.sendOtp({ phone });
  assert.match(sent.devCode, /^\d{6}$/);
  const verified = await Promise.allSettled([
    service.verifyOtp({ phone, code: sent.devCode }),
    service.verifyOtp({ phone, code: sent.devCode }),
  ]);
  assert.equal(verified.filter((r) => r.status === 'fulfilled').length, 1);
  assert.equal(verified.find((r) => r.status === 'fulfilled').value.isNewUser, true);
});

test('failed SMS delivery invalidates the code and returns a failure', async () => {
  const { service, stored } = authFixture({}, false);
  await assert.rejects(service.sendOtp({ phone }), (e) => e.getStatus() === 503);
  assert.equal(stored[0].isUsed, true);
});

test('banned users cannot obtain new access tokens through OTP', async () => {
  const { service } = authFixture({ user: { findUnique: async () => ({ id: 'banned', isBanned: true, isActive: true }) } });
  const sent = await service.sendOtp({ phone });
  await assert.rejects(service.verifyOtp({ phone, code: sent.devCode }), (e) => e.getStatus() === 401);
});

test('valid phone proof creates a user/profile/wallet and issues tokens', async () => {
  const user = { id: 'user-1', phone, role: 'ATHLETE', username: 'new_user' };
  let created = false;
  const { service, jwt, prisma } = authFixture();
  prisma.user.findUnique = async ({ where }) => where.id ? user : null;
  prisma.$transaction = async (fn) => fn({ user: { create: async ({ data }) => {
    assert.equal(data.phone, phone);
    assert.equal(data.profile.create.displayName, 'نام');
    assert.equal(data.wallet.create.balance, 0);
    created = true; return user;
  } } });
  const response = await service.register({ phone, username: 'new_user', displayName: 'نام', registerToken: jwt.sign({ phone, purpose: 'registration' }) });
  assert.equal(created, true);
  assert.equal(jwt.decode(response.accessToken).sub, user.id);
});

test('profile adapts field names, preserves preferences and ignores privileges in client input', async () => {
  const profile = { userId: 'u1', firstName: 'نام', lastName: 'قبلی', clientDetails: { medical_conditions: ['none'] }, points: 50 };
  const user = { id: 'u1', phone, role: 'ATHLETE', username: 'user1', profile };
  const tx = {
    profile: { findUnique: async () => profile, update: async ({ where, data }) => { assert.equal(where.userId, 'u1'); Object.assign(profile, data); } },
    user: { findUnique: async () => user, findMany: async () => [] },
  };
  const service = new ClientService({ ...tx, $transaction: async (fn) => fn(tx) });
  const result = await service.updateProfile('u1', { last_name: 'جدید', height: 180, gender: 'male', role: 'ADMIN', points: 9999, target_weight_kg: 75 }, 'u1');
  assert.equal(result.last_name, 'جدید');
  assert.equal(result.role, 'athlete');
  assert.equal(result.points, 50);
  assert.equal(result.target_weight_kg, 75);
  assert.deepEqual(result.medical_conditions, ['none']);
  assert.equal(result.id, result.auth_user_id);
  assert.equal(profile.displayName, 'نام جدید');
  assert.deepEqual(await service.profiles('u1', { id: 'u2' }), []);
  await assert.rejects(service.updateProfile('u1', {}, 'u2'), (e) => e.getStatus() === 403);
});

test('daily logs preserve editor JSON, upsert by owner/day, and scope all operations to the JWT owner', async () => {
  let row;
  let lastWhere;
  const model = {
    upsert: async ({ where, create, update }) => {
      assert.equal(where.userId_logDate.userId, 'u1');
      row = row ? { ...row, ...update } : { id: 'log-1', createdAt: new Date(), updatedAt: new Date(), ...create };
      return row;
    },
    findMany: async ({ where }) => { lastWhere = where; return [row]; },
    findFirst: async ({ where }) => where.userId === row.userId && where.id === row.id ? row : null,
    findFirstOrThrow: async () => row,
    updateMany: async ({ where, data }) => { lastWhere = where; Object.assign(row, data); return { count: 1 }; },
    deleteMany: async ({ where }) => { lastWhere = where; return { count: where.userId === row.userId ? 1 : 0 }; },
  };
  const service = new ClientService({ workoutDailyLog: model });
  const sessions = [{ day: 'روز اول', exercises: [{ type: 'superset', exercises: [{ sets: [{ seconds: 30, rpe: 8 }] }] }] }];
  const saved = await service.saveDailyLog('workout', 'u1', { log_date: '2026-11-03', sessions });
  assert.deepEqual(saved.sessions, sessions);
  await service.saveDailyLog('workout', 'u1', { log_date: '2026-11-03', sessions });
  assert.equal(row.id, saved.id);
  await service.dailyLogs('workout', 'u1', { log_date_gte: '2026-11-01' });
  assert.equal(lastWhere.userId, 'u1');
  assert.deepEqual(await service.dailyLogs('workout', 'u1', { user_id: 'u2' }), []);
  await assert.rejects(service.saveDailyLog('workout', 'u2', { sessions }, saved.id), (e) => e.getStatus() === 404);
  await assert.rejects(service.saveDailyLog('workout', 'u1', { user_id: 'u2', log_date: '2026-11-03', sessions }), (e) => e.getStatus() === 403);
  await assert.rejects(service.deleteDailyLog('workout', 'u2', saved.id), (e) => e.getStatus() === 404);
  assert.equal(lastWhere.userId, 'u2');
  await assert.rejects(service.saveDailyLog('workout', 'u1', { log_date: '2026-02-31', sessions }), (e) => e.getStatus() === 400);
});

test('database failure stops startup and health reports unavailable', async () => {
  const prisma = new PrismaService();
  prisma.$connect = async () => { throw new Error('offline'); };
  await assert.rejects(prisma.onModuleInit(), /offline/);
  const health = new HealthController({ $queryRaw: async () => { throw new Error('offline'); } });
  await assert.rejects(health.health(), (e) => e.getStatus() === 503);
});
