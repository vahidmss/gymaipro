require('ts-node/register/transpile-only');
require('reflect-metadata');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { ForbiddenException } = require('@nestjs/common');
const { TrainerDataService } = require('../src/modules/client/trainer-data.service');
const { TrainerConsoleService } = require('../src/modules/trainers/trainer-console.service');

test('TrainerDataService supports trainer-initiated client add and inactive/blocked status mapping', async () => {
  const emitted = [];
  let updatedActiveCount = null;
  let upsertedBlock = null;
  let deletedBlock = false;
  let relationStatus = 'ACCEPTED';

  const tx = {
    $queryRawUnsafe: async () => [],
    userBlock: {
      findFirst: async () => null,
      upsert: async (args) => { upsertedBlock = args; return {}; },
      deleteMany: async () => { deletedBlock = true; return { count: 1 }; },
    },
    trainerClientRelation: {
      findUniqueOrThrow: async () => ({
        id: 'rel-1',
        trainerId: 'trainer-1',
        athleteId: 'athlete-1',
        status: relationStatus,
        startDate: new Date(),
      }),
      upsert: async (args) => ({
        id: 'rel-1',
        trainerId: args.create.trainerId,
        athleteId: args.create.athleteId,
        status: args.create.status,
        startDate: args.create.startDate,
        endDate: null,
        notes: args.create.notes,
        createdAt: new Date(),
        updatedAt: new Date(),
        athlete: {
          id: 'athlete-1',
          username: 'ali',
          role: 'ATHLETE',
          profile: { firstName: 'علی', lastName: 'رضایی', displayName: 'علی رضایی', avatarUrl: null, height: 180, weight: 82, fitnessGoal: 'عضله‌سازی', streakDays: 5 },
        },
        trainer: { id: 'trainer-1', username: 'coach', role: 'TRAINER', profile: { displayName: 'مربی' } },
      }),
      update: async (args) => {
        relationStatus = args.data.status;
        return {
          id: 'rel-1',
          trainerId: 'trainer-1',
          athleteId: 'athlete-1',
          status: args.data.status,
          startDate: args.data.startDate ?? new Date(),
          endDate: args.data.endDate ?? null,
          notes: args.data.notes ?? null,
          createdAt: new Date(),
          updatedAt: new Date(),
        };
      },
      count: async () => (relationStatus === 'ACCEPTED' ? 1 : 0),
    },
    trainerDetail: {
      updateMany: async (args) => { updatedActiveCount = args.data.activeClientsCount; return { count: 1 }; },
    },
  };

  const prisma = {
    user: {
      findUnique: async ({ where }) => {
        if (where.id === 'trainer-1') return { id: 'trainer-1', role: 'TRAINER', isSystem: false, isActive: true, isBanned: false };
        if (where.id === 'athlete-1') return { id: 'athlete-1', role: 'ATHLETE', isSystem: false, isActive: true, isBanned: false };
        return null;
      },
    },
    trainerClientRelation: {
      findFirst: async () => ({ id: 'rel-1', trainerId: 'trainer-1', athleteId: 'athlete-1', status: relationStatus }),
    },
    $transaction: async (fn) => fn(tx),
  };

  const events = { user: (id, event) => emitted.push([id, event]) };
  const service = new TrainerDataService(prisma, events);

  // 1. Trainer adds athlete directly
  const created = await service.request('trainer-1', { trainer_id: 'trainer-1', client_id: 'athlete-1', status: 'active' });
  assert.equal(created.status, 'active');
  assert.equal(created.client.weight, 82);
  assert.equal(created.client.height, 180);
  assert.equal(updatedActiveCount, 1);
  assert.equal(emitted.length, 2);

  // 2. Trainer blocks client (previously 400 BadRequest)
  const blocked = await service.updateRelation('trainer-1', 'rel-1', { status: 'blocked' }, {});
  assert.equal(blocked.status, 'ended');
  assert.ok(upsertedBlock);

  // 3. Trainer reactivates ended client
  const reactivated = await service.updateRelation('trainer-1', 'rel-1', { status: 'active' }, {});
  assert.equal(reactivated.status, 'active');
  assert.equal(deletedBlock, true);
});

test('TrainerConsoleService enforces trainer role and client relation guard on overview', async () => {
  const prisma = {
    user: {
      findUnique: async ({ where }) => {
        if (where.id === 'athlete-only') return { id: 'athlete-only', role: 'ATHLETE', isSystem: false };
        if (where.id === 'trainer-1') return { id: 'trainer-1', role: 'TRAINER', isSystem: false, profile: {}, trainerDetail: null };
        return null;
      },
    },
    trainerClientRelation: {
      findUnique: async () => null,
    },
  };
  const service = new TrainerConsoleService(prisma, { user: () => {} });

  await assert.rejects(() => service.getDashboardSummary('athlete-only'), ForbiddenException);
  await assert.rejects(() => service.getClientOverview('trainer-1', 'stranger-athlete'), ForbiddenException);
});
