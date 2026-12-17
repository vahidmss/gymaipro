require('ts-node/register/transpile-only');
require('reflect-metadata');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { AthleteHubService } = require('../src/modules/client/athlete-hub.service');
const { PersonalDataService } = require('../src/modules/client/personal-data.service');
const { foodScale } = require('../src/common/food-stats');

test('AthleteHubService computes today summary, nutrition totals, water, and Epley 1RM PRs cleanly', async () => {
  const prisma = {
    profile: {
      findUnique: async () => ({
        userId: 'ath-1',
        weight: 80,
        height: 180,
        gender: 'MALE',
        streakDays: 6,
        points: 340,
        activeWorkoutProgramId: 'wp-1',
      }),
    },
    workoutProgram: {
      findMany: async () => [
        {
          id: 'wp-1',
          title: 'برنامه هایپرتروفی ۴ روزه',
          athleteId: 'ath-1',
          clientDocument: { data: { sessions: [{ day: 'شنبه' }, { day: 'دوشنبه' }] } },
        },
      ],
    },
    mealPlan: {
      findMany: async () => [
        {
          id: 'mp-1',
          title: 'رژیم عضله‌سازی',
          athleteId: 'ath-1',
          isActive: true,
          targetCalories: 2600,
          targetProtein: 170,
          targetCarbs: 300,
          targetFat: 75,
          clientDocument: {},
        },
      ],
    },
    workoutDailyLog: {
      findMany: async () => [
        {
          logDate: new Date('2026-12-17T00:00:00.000Z'),
          sessions: [
            {
              day: 'شنبه',
              exercises: [
                {
                  type: 'normal',
                  exerciseId: 101,
                  exerciseName: 'پرس سینه هالتر',
                  sets: [
                    { setNumber: 1, reps: 10, weight: 80, isCompleted: true },
                    { setNumber: 2, reps: 8, weight: 90, isCompleted: true },
                  ],
                },
              ],
            },
          ],
        },
      ],
    },
    foodDailyLog: {
      findUnique: async () => ({
        logDate: new Date('2026-12-17T00:00:00.000Z'),
        meals: [
          {
            title: 'ناهار',
            foods: [{ food_id: 1, amount: 200, unit: 'گرم' }],
          },
        ],
        supplements: [
          { name: 'کراتین', followedPlan: true },
          { name: 'امگا ۳', followedPlan: false },
        ],
      }),
    },
    waterDailyLog: {
      findUnique: async () => ({ amountMl: 1750, targetMl: 2750 }),
    },
    food: {
      findMany: async () => [
        { id: 1, name: 'سینه مرغ', calories: 165, protein: 31, carbs: 0, fat: 3.6, servingSize: 100, catalogData: {} },
      ],
    },
  };

  const svc = new AthleteHubService(prisma);
  const summary = await svc.getTodaySummary('ath-1', '2026-12-17');

  assert.equal(summary.streak_days, 6);
  assert.equal(summary.active_workout_program.id, 'wp-1');
  assert.equal(summary.workout_today.sets_count, 2);
  assert.equal(summary.workout_today.volume_kg, 1520);
  assert.equal(summary.nutrition_today.calories, 330);
  assert.equal(summary.nutrition_today.protein, 62);
  assert.equal(summary.nutrition_today.supplements_total, 2);
  assert.equal(summary.nutrition_today.supplements_completed, 1);
  assert.equal(summary.water_today.amount_ml, 1750);
  assert.equal(summary.recent_prs.length, 1);
  assert.equal(summary.recent_prs[0].exercise_id, 101);
  assert.equal(summary.recent_prs[0].best_1rm_kg, 114); // 90 * (1 + 8/30)
});

test('AthleteHubService upserts water and creates/deletes user-scoped custom foods', async () => {
  let createdFood = null;
  let deletedWhere = null;
  const prisma = {
    waterDailyLog: {
      upsert: async ({ create }) => ({ id: 'w-1', ...create, updatedAt: new Date('2026-12-17T00:00:00Z') }),
    },
    food: {
      create: async ({ data }) => {
        createdFood = { id: 9001, ...data };
        return createdFood;
      },
      deleteMany: async ({ where }) => {
        deletedWhere = where;
        return { count: 1 };
      },
    },
  };

  const svc = new AthleteHubService(prisma);
  const w = await svc.upsertWater('ath-1', { log_date: '2026-12-17', amount_ml: 2000, target_ml: 2500 });
  assert.equal(w.amount_ml, 2000);

  const food = await svc.createCustomFood('ath-1', {
    name: 'شیک خانگی',
    calories: 320,
    protein: 28,
    carbs: 35,
    fat: 7,
    serving_size_grams: 300,
    serving_unit: 'لیوان',
  });
  assert.equal(food.id, 9001);
  assert.equal(food.is_custom, true);
  assert.equal(food.meta.calories, 320);

  const del = await svc.deleteCustomFood('ath-1', 9001);
  assert.equal(del.deleted, true);
  assert.equal(deletedWhere.createdByUserId, 'ath-1');
  assert.equal(deletedWhere.isCustom, true);
});

test('PersonalDataService allows accepted trainer to query athlete confidential_user_info via profile_id', async () => {
  const prisma = {
    user: {
      findUnique: async () => ({ role: 'TRAINER' }),
    },
    trainerClientRelation: {
      findFirst: async ({ where }) =>
        where.trainerId === 'tr-1' && where.athleteId === 'ath-9' ? { id: 'rel-1' } : null,
    },
    clientDocument: {
      findMany: async ({ where }) =>
        where.userId === 'ath-9'
          ? [
              {
                id: 'doc-1',
                kind: 'confidential_user_info',
                key: 'singleton',
                userId: 'ath-9',
                data: { profile_id: 'ath-9', is_consented: true },
                createdAt: new Date(),
                updatedAt: new Date(),
              },
            ]
          : [],
    },
  };

  const svc = new PersonalDataService(prisma);
  const rows = await svc.list('confidential_user_info', 'tr-1', { profile_id: 'ath-9' });
  assert.equal(rows.length, 1);
  assert.equal(rows[0].is_consented, true);
});

test('foodScale supports scoop, palm, slice and cup Persian/English serving units accurately', () => {
  const whey = { calories: 400, servingSize: 100, catalogData: {} };
  assert.equal(foodScale(whey, 1, 'اسکوپ'), 0.3);
  assert.equal(foodScale(whey, 1, 'پیمانه / لیوان'), 1.5);
  assert.equal(foodScale(whey, 1, 'palm_medium'), 1.15);
  assert.equal(foodScale(whey, 2, 'برش'), 0.6);
});
