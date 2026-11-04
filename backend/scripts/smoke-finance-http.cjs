// Local HTTP contracts. Only isolated fixture accounts are mutated.
require('dotenv').config({ quiet: true });
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { JwtService } = require('@nestjs/jwt');
const { createPrismaClient } = require('./prisma-client.cjs');
const target = new URL(process.env.DATABASE_URL);
if (!['localhost', '127.0.0.1'].includes(target.hostname) || decodeURIComponent(target.pathname) !== '/GymAI' || process.env.NODE_ENV !== 'development') {
  throw Error('Finance HTTP smoke requires the local GymAI development database');
}
const prisma = createPrismaClient();
const ids = Array.from({ length: 3 }, () => randomUUID());
const [buyer, admin, other] = ids;
const users = new Map();
const suffix = Date.now().toString().slice(-8);
const jwt = new JwtService({ secret: process.env.JWT_SECRET });
const base = `http://127.0.0.1:${process.env.PORT || 3001}/${process.env.API_PREFIX || 'api'}`;
async function request(user, method, path, body, expected = 200) {
  const token = user ? jwt.sign({ sub: user, phone: users.get(user).phone, role: users.get(user).role }, { expiresIn: '5m' }) : null;
  const response = await fetch(base + path, { method, signal: AbortSignal.timeout(15000), headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) }, ...(body ? { body: JSON.stringify(body) } : {}) });
  assert.equal(response.status, expected, `${method} ${path}: unexpected HTTP ${response.status}`);
  return response.json();
}
async function main() {
  assert.ok(process.env.JWT_SECRET, 'Configured JWT secret is required');
  for (const [i, id] of ids.entries()) {
    const user = await prisma.user.create({ data: { id, phone: `098${suffix.slice(-6)}${i}0`, username: `fh_${suffix}_${i}`,
      role: id === admin ? 'ADMIN' : id === other ? 'TRAINER' : 'ATHLETE', profile: { create: { displayName: 'Isolated HTTP fixture' } }, wallet: { create: { balance: id === buyer ? 1000000 : 0 } } } });
    users.set(id, user);
  }
  await request(null, 'GET', '/finance/features/status', null, 401);
  await request(buyer, 'POST', '/finance/checkout', { kind: 'COACH_PLAN', paymentMethod: 'wallet', requestKey: randomUUID(), expectedUserId: other }, 403);
  const key = randomUUID();
  const cart = { kind: 'COACH_PLAN', sku: 'coach_pro', paymentMethod: 'wallet', requestKey: key, amountRial: 1 };
  const sale = await request(buyer, 'POST', '/finance/checkout', cart, 201);
  assert.equal(sale.status, 'completed');
  assert.equal(sale.paid, true);
  const again = await request(buyer, 'POST', '/finance/checkout', cart, 201);
  assert.equal(again.transaction_id, sale.transaction_id);
  await request(other, 'GET', `/finance/orders/${sale.transaction_id}`, null, 403);
  await request(buyer, 'POST', '/finance/resources/subscriptions', { status: 'active', price: 0 }, 403);
  await request(buyer, 'GET', '/finance/resources/discount_codes', null, 403);
  await request(buyer, 'POST', `/finance/wallet/${other}/adjust`, { amount: 9999999, reason: 'Unauthorized', requestKey: randomUUID() }, 403);
  await request(buyer, 'GET', '/admin/users', null, 403);
  const subs = await request(buyer, 'GET', '/finance/resources/subscriptions');
  assert.equal(subs.length, 1);
  assert.equal(subs[0].user_id, buyer);
  assert.ok(subs[0].expiry_date);
  assert.equal((await request(buyer, 'GET', '/finance/features/status')).can_generate, true);
  assert.equal((await request(buyer, 'GET', '/finance/features/status')).has_pass, false);
  const program = await prisma.workoutProgram.create({ data: { athleteId: buyer, title: 'Owned HTTP AI fixture' } });
  const started = await request(buyer, 'POST', '/finance/subscriptions/start', { programId: program.id, deliveredAt: '2100-01-01' }, 201);
  assert.equal(started.metadata.entitlement_started, true);
  assert.equal((await request(buyer, 'GET', '/finance/features/status')).has_pass, true);
  const ownRows = await request(admin, 'GET', `/admin/users?ids=${encodeURIComponent(JSON.stringify(ids))}&limit=200`);
  assert.equal(ownRows.length, 3);
  const report = await request(admin, 'GET', '/admin/finance/report');
  assert.ok(report && typeof report === 'object');
  const referral = { username: users.get(other).username };
  await request(buyer, 'POST', '/client/referrals', referral, 201);
  await request(buyer, 'POST', '/client/referrals', referral, 201);
  await request(buyer, 'POST', '/client/referrals', { username: users.get(admin).username }, 400);
  await request(other, 'POST', '/client/referrals', { username: users.get(buyer).username }, 400);
  assert.equal((await request(other, 'GET', '/client/referrals')).total_referrals, 1);
  const progress = await request(other, 'GET', '/gamification/achievement-progress');
  assert.equal(progress.find(a => a.achievement_id === 'invite_1').current_value, 1);
  const custom = await prisma.clientDocument.create({ data: { userId: other, kind: 'custom_exercises', key: randomUUID(), data: { is_public: true } } });
  const exercise = await request(other, 'POST', '/client/exercises', { id: 1, source_custom_id: custom.id, name: 'Isolated custom fixture', main_muscle: 'Fixture' }, 201);
  assert.equal((await request(buyer, 'GET', `/client/exercises?id=${exercise.id}`)).length, 1);
  await request(buyer, 'POST', '/client/exercises', { id: exercise.id, source_custom_id: custom.id, name: 'Unauthorized' }, 403);
  await request(other, 'DELETE', `/client/exercises/${exercise.id}`);
  assert.equal((await request(buyer, 'GET', `/client/exercises?id=${exercise.id}`)).length, 0);
  console.log('PASS: immutable owned referral, cycle rejection, server invite achievement, published custom exercise and soft archive');
  await request(admin, 'PATCH', `/admin/users/${admin}`, { is_banned: true }, 403);
  await request(admin, 'POST', `/finance/orders/${sale.transaction_id}/refund`, { reason: 'Isolated HTTP fixture refund' }, 201);
  assert.equal((await request(buyer, 'GET', `/finance/orders/${sale.transaction_id}`)).status, 'refunded');
  await prisma.user.update({ where: { id: buyer }, data: { isBanned: true } });
  await request(buyer, 'GET', '/finance/features/status', null, 401);
  console.log('PASS: HTTP JWT/session/owner/admin guards, server fulfillment, snake_case contracts, entitlement start, refund and live ban');
}
async function cleanup() {
  const own = { in: ids };
  await prisma.financeAudit.deleteMany({ where: { OR: [{ actorId: own }, { userId: own }] } });
  await prisma.financeSubscription.deleteMany({ where: { userId: own } });
  await prisma.financeOrder.deleteMany({ where: { userId: own } });
  await prisma.featureUsage.deleteMany({ where: { userId: own } });
  await prisma.exercise.deleteMany({ where: { createdById: own, isCustom: true } });
  await prisma.user.deleteMany({ where: { id: own } });
}
main().catch(error => { console.error(error.message); process.exitCode = 1; }).finally(async () => {
  try { await cleanup(); } finally { await prisma.$disconnect(); }
});
