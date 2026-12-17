require('ts-node/register/transpile-only');
require('reflect-metadata');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { TrainerConsoleService } = require('../src/modules/trainers/trainer-console.service');
const { ClientService } = require('../src/modules/client/client.service');

test('TrainerConsoleService.assignTemplate writes canonical workout sessions and fulfills paid subscription', async () => {
  let createdWorkout = null;
  let updatedPurchase = null;
  let incrementedUsage = false;
  const emitted = [];

  const tx = {
    workoutProgram: {
      create: async (args) => {
        createdWorkout = args.data;
        return { id: 'prog-new-1', ...args.data };
      },
    },
    trainerProgramTemplate: {
      update: async () => {
        incrementedUsage = true;
        return {};
      },
    },
    trainerPurchase: {
      findFirst: async () => ({
        id: 'sub-1',
        trainerId: 'trainer-1',
        userId: 'athlete-1',
        serviceType: 'training',
        programStatus: 'not_started',
        escrowStatus: 'in_platform',
      }),
      update: async (args) => {
        updatedPurchase = args.data;
        return { id: 'sub-1', ...args.data };
      },
    },
  };

  const prisma = {
    user: {
      findUnique: async () => ({ id: 'trainer-1', role: 'TRAINER', isSystem: false }),
    },
    trainerClientRelation: {
      findUnique: async () => ({ id: 'rel-1', status: 'ACCEPTED' }),
    },
    trainerProgramTemplate: {
      findFirst: async () => ({
        id: 'tpl-1',
        trainerId: 'trainer-1',
        kind: 'workout',
        title: 'هایپرتروفی ۴ روزه',
        description: 'برنامه حجمی پایه',
        durationWeeks: 6,
        payload: {
          sessions: [
            {
              id: 'day-1',
              day: 'شنبه - بالاتنه',
              exercises: [
                { id: 'ex-1', exercise_id: 'ex-1', name: 'پرس سینه', sets: [{ reps: 10 }, { reps: 10 }] },
              ],
            },
          ],
        },
      }),
    },
    $transaction: async (fn) => fn(tx),
  };

  const service = new TrainerConsoleService(prisma, {
    user: (id, evt, data) => emitted.push([id, evt, data]),
  });

  const result = await service.assignTemplate('trainer-1', 'tpl-1', {
    athleteId: 'athlete-1',
    customTitle: 'هایپرتروفی اختصاصی علی',
    subscriptionId: 'sub-1',
  });

  assert.equal(result.kind, 'workout');
  assert.equal(result.id, 'prog-new-1');
  assert.equal(result.fulfilledSubscriptionId, 'sub-1');
  assert.equal(incrementedUsage, true);
  assert.equal(createdWorkout.athleteId, 'athlete-1');
  assert.equal(createdWorkout.clientDocument.program_name, 'هایپرتروفی اختصاصی علی');
  assert.equal(createdWorkout.clientDocument.data.sessions.length, 1);
  assert.equal(createdWorkout.clientDocument.data.sessions[0].day, 'شنبه - بالاتنه');
  assert.equal(updatedPurchase.programId, 'prog-new-1');
  assert.equal(updatedPurchase.programStatus, 'sent');
  assert.equal(updatedPurchase.escrowStatus, 'hold');
  assert.ok(updatedPurchase.editableUntil instanceof Date);
  assert.ok(updatedPurchase.releaseAt instanceof Date);
  assert.equal(emitted.length, 1);
});

test('TrainerConsoleService.assignTemplate writes canonical meal days and macro targets', async () => {
  let createdMeal = null;

  const tx = {
    mealPlan: {
      create: async (args) => {
        createdMeal = args.data;
        return { id: 'meal-new-1', ...args.data };
      },
    },
    trainerProgramTemplate: {
      update: async () => ({}),
    },
  };

  const prisma = {
    user: {
      findUnique: async () => ({ id: 'trainer-1', role: 'TRAINER', isSystem: false }),
    },
    trainerClientRelation: {
      findUnique: async () => ({ id: 'rel-1', status: 'ACCEPTED' }),
    },
    trainerProgramTemplate: {
      findFirst: async () => ({
        id: 'tpl-meal-1',
        trainerId: 'trainer-1',
        kind: 'meal',
        title: 'رژیم کات ۲۲۰۰',
        description: 'پرپروتئین',
        durationWeeks: 4,
        payload: {
          target_calories: 2200,
          target_protein: 180,
          target_carbs: 210,
          target_fat: 65,
          days: [{ day_of_week: 0, title: 'روز پایه', meals: [] }],
        },
      }),
    },
    $transaction: async (fn) => fn(tx),
  };

  const service = new TrainerConsoleService(prisma, { user: () => {} });
  const res = await service.assignTemplate('trainer-1', 'tpl-meal-1', {
    athleteId: 'athlete-1',
  });

  assert.equal(res.kind, 'meal');
  assert.equal(res.id, 'meal-new-1');
  assert.equal(res.fulfilledSubscriptionId, null);
  assert.equal(createdMeal.targetCalories, 2200);
  assert.equal(createdMeal.targetProtein, 180);
  assert.equal(createdMeal.clientDocument.data.days.length, 1);
});

test('TrainerConsoleService.getClients maps userBlock rows to blocked status and supports blocked segment', async () => {
  const prisma = {
    user: {
      findUnique: async () => ({ id: 'trainer-1', role: 'TRAINER', isSystem: false }),
    },
    trainerClientRelation: {
      findMany: async () => [
        {
          id: 'rel-active',
          trainerId: 'trainer-1',
          athleteId: 'ath-1',
          status: 'ACCEPTED',
          startDate: new Date(),
          endDate: null,
          createdAt: new Date(),
          updatedAt: new Date(),
          athlete: {
            id: 'ath-1',
            username: 'ali',
            role: 'ATHLETE',
            profile: { firstName: 'علی', lastName: 'رضایی', displayName: 'علی رضایی', lastActivityDate: new Date() },
          },
        },
        {
          id: 'rel-blocked',
          trainerId: 'trainer-1',
          athleteId: 'ath-2',
          status: 'TERMINATED',
          startDate: new Date(),
          endDate: new Date(),
          createdAt: new Date(),
          updatedAt: new Date(),
          athlete: {
            id: 'ath-2',
            username: 'reza',
            role: 'ATHLETE',
            profile: { firstName: 'رضا', lastName: 'کریمی', displayName: 'رضا کریمی', lastActivityDate: new Date() },
          },
        },
      ],
    },
    workoutDailyLog: { findMany: async () => [] },
    foodDailyLog: { findMany: async () => [] },
    trainerPurchase: { findMany: async () => [] },
    trainerClientNote: { findMany: async () => [] },
    trainerCheckIn: { findMany: async () => [] },
    userBlock: { findMany: async () => [{ blockedId: 'ath-2' }] },
  };

  const service = new TrainerConsoleService(prisma, { user: () => {} });
  const res = await service.getClients('trainer-1', { segment: 'blocked' });

  assert.equal(res.counts.active, 1);
  assert.equal(res.counts.blocked, 1);
  assert.equal(res.items.length, 1);
  assert.equal(res.items[0].athlete.id, 'ath-2');
  assert.equal(res.items[0].status, 'blocked');
});

test('ClientService.updateProfile persists trainer experience_years and specializations into TrainerDetail', async () => {
  let trainerDetailUpsert = null;
  let savedProfileData = {};

  const tx = {
    profile: {
      update: async (args) => {
        savedProfileData = args.data;
        return {};
      },
    },
    trainerDetail: {
      upsert: async (args) => {
        trainerDetailUpsert = args;
        return {};
      },
    },
  };

  const prisma = {
    profile: {
      findUnique: async () => ({
        userId: 'trainer-1',
        firstName: 'سارا',
        lastName: 'احمدی',
        displayName: 'سارا احمدی',
        bio: 'قدیمی',
        clientDetails: {},
      }),
    },
    user: {
      findUnique: async () => ({
        id: 'trainer-1',
        username: 'coach1',
        phoneNumber: '09120000001',
        email: null,
        role: 'TRAINER',
        isSystem: false,
        createdAt: new Date(),
        updatedAt: new Date(),
        profile: {
          firstName: 'سارا',
          lastName: 'احمدی',
          displayName: 'سارا احمدی',
          bio: savedProfileData.bio || 'قدیمی',
          clientDetails: savedProfileData.clientDetails || {},
          createdAt: new Date(),
          updatedAt: new Date(),
        },
        trainerDetail: trainerDetailUpsert
          ? {
              experienceYears: trainerDetailUpsert.create.experienceYears,
              specializations: trainerDetailUpsert.create.specializations,
              score: 4.9,
              reviewsCount: 5,
              activeClientsCount: 3,
            }
          : null,
      }),
      findUniqueOrThrow: async () => ({
        id: 'trainer-1',
        role: 'TRAINER',
        isSystem: false,
      }),
      findMany: async () => [
        {
          id: 'trainer-1',
          username: 'coach1',
          phoneNumber: '09120000001',
          email: null,
          role: 'TRAINER',
          isSystem: false,
          createdAt: new Date(),
          updatedAt: new Date(),
          profile: {
            firstName: 'سارا',
            lastName: 'احمدی',
            displayName: 'سارا احمدی',
            bio: savedProfileData.bio || 'قدیمی',
            clientDetails: savedProfileData.clientDetails || {},
          },
          trainerDetail: trainerDetailUpsert
            ? {
                experienceYears: trainerDetailUpsert.create.experienceYears,
                specializations: trainerDetailUpsert.create.specializations,
                score: 4.9,
                reviewsCount: 5,
                activeClientsCount: 3,
              }
            : null,
        },
      ],
    },
    $transaction: async (fn) => fn(tx),
  };

  const service = new ClientService(prisma, { user: () => {} });
  const updated = await service.updateProfile('trainer-1', {
    bio: 'مربی رسمی بدنسازی و تغذیه',
    experience_years: 8,
    specializations: ['بدنسازی', 'کاهش وزن'],
  });

  assert.ok(trainerDetailUpsert);
  assert.equal(trainerDetailUpsert.create.experienceYears, 8);
  assert.equal(trainerDetailUpsert.create.specializations, 'بدنسازی, کاهش وزن');
  assert.equal(updated.experience_years, 8);
  assert.deepEqual(updated.specializations, ['بدنسازی', 'کاهش وزن']);
});
