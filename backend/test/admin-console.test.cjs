require('ts-node/register/transpile-only');
require('reflect-metadata');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { BadRequestException, ForbiddenException } = require('@nestjs/common');
const { AdminConsoleService } = require('../src/modules/admin/admin-console.service');
const { discountRow } = require('../src/modules/finance/finance.resources');

test('AdminConsoleService blocks self-moderation and logs immutable before/after audit on user ban', async () => {
  const auditLogs = [];
  const events = [];

  const revokedSessions = [];
  const usersById = {
    u2: { id: 'u2', role: 'ATHLETE', isBanned: false, isActive: true, isSystem: false, phone: '09120000000', username: 'user2', profile: { displayName: 'کاربر دو' } },
    'admin-last': { id: 'admin-last', role: 'ADMIN', isBanned: false, isActive: true, isSystem: false, phone: '09120000001', username: 'last_admin', profile: { displayName: 'آخرین ادمین' } },
  };
  const findUnique = async ({ where }) => usersById[where.id] || null;

  const prisma = {
    user: { findUnique },
    $transaction: async (fn) =>
      fn({
        $queryRaw: async () => [],
        user: {
          findUnique,
          count: async () => 0,
          update: async ({ where, data }) => ({ id: where.id, ...data }),
        },
        trainerPurchase: {
          count: async () => 0,
        },
        trainerDetail: {
          upsert: async () => ({}),
        },
        clientDocument: {
          deleteMany: async ({ where }) => {
            revokedSessions.push(where);
            return { count: 1 };
          },
        },
      }),
    adminAuditLog: {
      create: async ({ data }) => {
        auditLogs.push(data);
        return { id: 'audit-1', ...data };
      },
    },
  };

  const svc = new AdminConsoleService(prisma, { user: (...args) => events.push(args) });

  await assert.rejects(
    () => svc.moderateUser('admin-1', 'admin-1', { isBanned: true, reason: 'self test' }),
    ForbiddenException,
  );

  await assert.rejects(
    () => svc.moderateUser('admin-1', 'admin-last', { isBanned: true, reason: 'ban last admin' }),
    ForbiddenException,
  );

  const res = await svc.moderateUser('admin-1', 'u2', {
    isBanned: true,
    reason: 'ارسال مکرر پیام اسپم',
  });
  assert.equal(res.isBanned, true);
  assert.equal(res.isActive, false);
  assert.equal(revokedSessions.length, 1);
  assert.equal(revokedSessions[0].kind, 'auth_refresh_session');
  assert.equal(auditLogs.length, 1);
  assert.equal(auditLogs[0].action, 'USER_BANNED');
  assert.equal(auditLogs[0].severity, 'critical');
  assert.equal(auditLogs[0].beforeState.isBanned, false);
  assert.equal(auditLogs[0].afterState.isBanned, true);
  assert.equal(events.length, 1);
});

test('AdminConsoleService enforces rejection reason on custom exercise and recomputes score on review delete', async () => {
  const auditLogs = [];
  let syncedExercise = null;
  let updatedTrainerScore = null;

  const prisma = {
    clientDocument: {
      findFirst: async () => ({
        id: 'doc-ex-1',
        userId: 'trainer-1',
        kind: 'custom_exercises',
        data: { name: 'پرس سینه دمبل شیبدار', is_public: true, approved: false },
        user: { id: 'trainer-1', username: 'coach', role: 'TRAINER', profile: { displayName: 'مربی' } },
      }),
    },
    trainerReview: {
      findUnique: async () => ({
        id: 'rev-1',
        trainerDetailId: 'td-1',
        rating: 1,
        comment: 'spam',
        trainerDetail: { id: 'td-1' },
        athlete: { id: 'u1', username: 'u1', role: 'ATHLETE', profile: { displayName: 'کاربر' } },
      }),
    },
    $transaction: async (fn) =>
      fn({
        clientDocument: { update: async () => ({}) },
        exercise: {
          upsert: async (args) => { syncedExercise = args; return {}; },
          updateMany: async () => ({ count: 1 }),
        },
        trainerReview: {
          delete: async () => ({}),
          aggregate: async () => ({ _avg: { rating: 4.8 }, _count: 5 }),
        },
        trainerDetail: {
          update: async (args) => { updatedTrainerScore = args.data; return {}; },
        },
      }),
    adminAuditLog: {
      create: async ({ data }) => { auditLogs.push(data); return { id: 'a', ...data }; },
    },
  };

  const svc = new AdminConsoleService(prisma, { user: () => {} });

  await assert.rejects(
    () => svc.reviewCustomExercise('admin-1', 'doc-ex-1', { decision: 'rejected', reason: '' }),
    BadRequestException,
  );

  const approved = await svc.reviewCustomExercise('admin-1', 'doc-ex-1', { decision: 'approved' });
  assert.equal(approved.approved, true);
  assert.ok(syncedExercise);

  const deleted = await svc.deleteReview('admin-1', 'rev-1', 'اسپم');
  assert.equal(deleted.deleted, true);
  assert.equal(updatedTrainerScore.score, 4.8);
  assert.equal(updatedTrainerScore.reviewsCount, 5);
  assert.equal(auditLogs.length, 2);
});

test('discountRow exposes compatible is_active and max_usage aliases alongside status and max_total_usage', () => {
  const row = discountRow({
    id: 'd1',
    code: 'SAVE20',
    title: 'تخفیف',
    description: '',
    type: 'percentage',
    value: 20,
    status: 'active',
    maxDiscountRial: null,
    minPurchaseRial: 0,
    maxTotalUsage: 50,
    maxUsagePerUser: 1,
    usedCount: 3,
    startDate: null,
    expiryDate: null,
    allowedUsers: [],
    blockedUsers: [],
    categories: [],
    newUsersOnly: false,
    createdBy: 'admin-1',
    metadata: {},
    createdAt: new Date(),
    updatedAt: new Date(),
  });
  assert.equal(row.is_active, true);
  assert.equal(row.status, 'active');
  assert.equal(row.max_usage, 50);
  assert.equal(row.max_total_usage, 50);
});
