// Exercises the real HTTP API and PostgreSQL using disposable users only.
require('dotenv').config();
const assert = require('node:assert/strict');
const { randomInt } = require('node:crypto');
const { createPrismaClient } = require('./prisma-client.cjs');
const url = new URL(process.env.DATABASE_URL);
if (!['127.0.0.1', 'localhost'].includes(url.hostname) || decodeURIComponent(url.pathname) !== '/GymAI') {
  throw new Error('Smoke checks are restricted to the local GymAI database.');
}
if (process.env.NODE_ENV === 'production' || process.env.SMS_TRANSPORT !== 'console') {
  throw new Error('Enable the development-only console SMS transport first. No real SMS may be sent by this test.');
}
const base = `http://127.0.0.1:${process.env.PORT || 3001}/${process.env.API_PREFIX || 'api'}`;
const prisma = createPrismaClient({ log: [] });
const fixtures = [];
const startedAt = new Date();
async function call(method, path, data, token, expected = 200) {
  const response = await fetch(base + path, {
    method, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    ...(data === undefined ? {} : { body: JSON.stringify(data) }), signal: AbortSignal.timeout(15000),
  });
  assert.equal(response.status, expected, `${method} ${path}: unexpected status ${response.status}`);
  return response.json();
}
async function newUser() {
  let phone;
  do { phone = '09' + String(randomInt(100000000, 1000000000)); }
  while (await prisma.user.findUnique({ where: { phone } }));
  const username = 'local_smoke_' + randomInt(100000, 999999);
  const fixture = { phone, username };
  fixtures.push(fixture);
  const sent = await call('POST', '/auth/send-otp', { phone }, undefined, 201);
  assert.match(sent.devCode, /^\d{6}$/);
  const proof = await call('POST', '/auth/verify-otp', { phone, code: sent.devCode }, undefined, 201);
  assert.equal(proof.isNewUser, true);
  const account = await call('POST', '/auth/register', { phone, username, registerToken: proof.registerToken }, undefined, 201);
  fixture.id = account.user.id;
  return { ...fixture, token: account.accessToken };
}
(async () => {
  try {
    assert.equal((await call('GET', '/health')).service, 'gymaipro');
    await call('POST', '/auth/register', { phone: '09123456789', username: 'unverified' }, undefined, 400);
    const a = await newUser();
    const b = await newUser();
    console.log('PASS: OTP, registration and JWT authentication');
    assert.equal((await call('GET', '/users/me', undefined, a.token)).id, a.id);
    await call('GET', '/client/profiles', undefined, undefined, 401);
    const profile = await call('PATCH', `/client/profiles/${a.id}`, { first_name: 'تست', last_name: 'لوکال', height: 178, weight: 75, gender: 'male', role: 'ADMIN', points: 999999 }, a.token);
    assert.equal(profile.first_name, 'تست');
    assert.equal(profile.role, 'athlete');
    assert.equal(profile.points, 50);
    await call('PATCH', `/client/profiles/${a.id}`, { first_name: 'other' }, b.token, 403);
    console.log('PASS: profile round trip and ownership/privilege protection');
    const sessions = [{ id: 'session-1', day: 'روز اول', exercises: [{ id: 'exercise-1', type: 'normal', exercise_id: 1, exercise_name: 'Squat', tag: 'legs', style: 'sets_reps', sets: [{ reps: 8, weight: 40, rpe: 7 }] }] }];
    const workout = await call('POST', '/client/workout-daily-logs', { user_id: a.id, log_date: '2026-11-03', sessions }, a.token, 201);
    assert.deepEqual((await call('GET', '/client/workout-daily-logs?log_date=2026-11-03', undefined, a.token))[0].sessions, sessions);
    const savedAgain = await call('POST', '/client/workout-daily-logs', { log_date: '2026-11-03', sessions }, a.token, 201);
    assert.equal(savedAgain.id, workout.id);
    await call('PATCH', `/client/workout-daily-logs/${workout.id}`, { sessions: [] }, b.token, 404);
    assert.deepEqual(await call('GET', '/client/workout-daily-logs', undefined, b.token), []);
    await call('PATCH', `/client/workout-daily-logs/${workout.id}`, { sessions: [] }, a.token);
    console.log('PASS: workout persistence, daily upsert and account isolation');
    const meals = [{ name: 'صبحانه', foods: [{ name: 'نان', amount: 100, calories: 250 }] }];
    const food = await call('POST', '/client/food-logs', { log_date: '2026-11-03', meals, supplements: [{ name: 'Vitamin D' }] }, a.token, 201);
    const foodRows = await call('GET', '/client/food-logs?log_date=2026-11-03', undefined, a.token);
    assert.deepEqual(foodRows[0].meals, meals);
    assert.equal(foodRows[0].supplements.length, 1);
    await call('PATCH', `/client/food-logs/${food.id}`, { meals: [] }, a.token);
    console.log('PASS: food document and supplement persistence');
    for (const [resource, nameKey] of [['workout-programs', 'program_name'], ['meal-plans', 'plan_name']]) {
      const document = { [nameKey]: 'برنامه تست', user_id: a.id, data: { sessions: [{ type: 'superset' }] } };
      const plan = await call('POST', `/client/${resource}`, document, a.token, 201);
      const rows = await call('GET', `/client/${resource}?id=${plan.id}`, undefined, a.token);
      assert.deepEqual(rows[0].data, document.data);
      assert.equal(rows[0][nameKey], document[nameKey]);
      await call('PATCH', `/client/${resource}/${plan.id}`, { [nameKey]: 'تغییر نام' }, a.token);
      await call('PATCH', `/client/${resource}/${plan.id}`, { [nameKey]: 'other' }, b.token, 404);
      await call('DELETE', `/client/${resource}/${plan.id}`, undefined, a.token);
    }
    console.log('PASS: workout and meal program editor documents');
    await call('DELETE', `/client/workout-daily-logs/${workout.id}`, undefined, a.token);
    await call('DELETE', `/client/food-logs/${food.id}`, undefined, a.token);
    console.log('Local smoke checks passed.');
  } finally {
    // Only exact usernames and phones allocated by this invocation are removed.
    for (const item of fixtures) {
      await prisma.user.deleteMany({ where: { username: item.username, phone: item.phone } });
      await prisma.otpCode.deleteMany({ where: { phone: item.phone, createdAt: { gte: startedAt } } });
    }
    await prisma.$disconnect();
  }
})().catch((error) => { console.error(error.message); process.exitCode = 1; });
