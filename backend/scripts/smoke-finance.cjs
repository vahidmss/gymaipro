// Real PostgreSQL transitions; no HTTP listener, bank, SMS, push or AI call.
require('dotenv').config({ quiet: true });
require('ts-node/register/transpile-only');
require('reflect-metadata');
const assert = require('node:assert/strict');
const { randomUUID, randomInt } = require('node:crypto');
const { createPrismaClient } = require('./prisma-client.cjs');
const { FinanceStore } = require('../src/modules/finance/finance.store');
const { FinanceCatalog } = require('../src/modules/finance/finance.catalog');
const { FinanceService } = require('../src/modules/finance/finance.service');
const { FinanceResources } = require('../src/modules/finance/finance.resources');

const target = new URL(process.env.DATABASE_URL);
if (!['localhost', '127.0.0.1'].includes(target.hostname) || decodeURIComponent(target.pathname) !== '/GymAI' || process.env.NODE_ENV !== 'development') {
  throw Error('Finance smoke requires the local GymAI development database');
}
const prisma = createPrismaClient();
const ids = Array.from({ length: 4 }, () => randomUUID());
const [buyer, trainer, admin, stranger] = ids;
const suffix = Date.now().toString().slice(-8);
let sequence = randomInt(1000000000000, 9999999999999);
const gatewayPayments = new Map();
const gateway = {
  ready() {},
  async request(id, amount) { const track = String(++sequence); gatewayPayments.set(track, { result: 100, amount, orderId: id, refNumber: track }); return track; },
  async verify(track) { return gatewayPayments.get(track) || { result: 202 }; },
};
const store = new FinanceStore(prisma, { user() {} });
const catalog = new FinanceCatalog(store);
const finance = new FinanceService(store, catalog, gateway);
const resources = new FinanceResources(store, finance, catalog);
const key = () => randomUUID();
async function denied(work) { await assert.rejects(work, e => [400, 403, 404].includes(e.getStatus?.())); }

async function main() {
  for (const [i, id] of ids.entries()) {
    await prisma.user.create({ data: { id, phone: `099${suffix.slice(-6)}${i}0`, username: `finance_${suffix}_${i}`,
      role: id === trainer ? 'TRAINER' : id === admin ? 'ADMIN' : 'ATHLETE', profile: { create: { displayName: 'Finance isolated fixture',
        ...(id === trainer ? { clientDetails: { monthly_training_cost: 200000, monthly_diet_cost: 100000, service_training_enabled: true, service_diet_enabled: true, service_package_enabled: true } } : {}) } },
      wallet: { create: { balance: id === buyer ? 2000000 : 0 } }, ...(id === trainer ? { trainerDetail: { create: {} } } : {}) } });
  }
  const before = (await prisma.wallet.findUniqueOrThrow({ where: { userId: buyer } })).balance;
  const input = { kind: 'COACH_PLAN', sku: 'coach_pro', paymentMethod: 'wallet', requestKey: key(), amountRial: 1, validity_days: 9999 };
  const results = await Promise.all([finance.checkout(buyer, input), finance.checkout(buyer, input)]);
  assert.equal(results[0].transaction_id, results[1].transaction_id);
  const paid = await prisma.financeOrder.findUniqueOrThrow({ where: { id: results[0].transaction_id } });
  assert.equal(paid.amountRial, (await catalog.price(prisma, 'coach_pro')).price_rial);
  assert.equal((await prisma.wallet.findUniqueOrThrow({ where: { userId: buyer } })).balance, before - paid.amountRial / 10);
  assert.equal(await prisma.financeSubscription.count({ where: { userId: buyer } }), 1);
  assert.equal((await prisma.featureUsage.findFirstOrThrow({ where: { userId: buyer, feature: 'workout_program_generation' } })).count, 1);
  await denied(() => finance.checkout(buyer, { ...input, sku: 'free', amountRial: 0 }));
  await denied(() => finance.status(stranger, paid.id));
  await denied(() => resources.walletAdmin(buyer, stranger, { requestKey: key(), amount: 1, reason: 'invalid' }));
  await denied(() => resources.saveDiscount(buyer, { code: 'INVALID' }));
  console.log('PASS: authoritative rial price, concurrent checkout idempotency, identity and admin guards');

  const program = await prisma.workoutProgram.create({ data: { athleteId: buyer, title: 'Finance AI fixture', clientDocument: { is_ai_generated: true } } });
  const started = await finance.startEntitlement(buyer, { programId: program.id, deliveredAt: '2100-01-01' });
  const again = await finance.startEntitlement(buyer, { programId: program.id });
  assert.equal(started.expiryDate.getTime(), again.expiryDate.getTime());
  assert.ok(started.expiryDate < new Date('2100-01-01'));
  const discount = await resources.saveDiscount(admin, { code: `FIN_${suffix}`, title: 'Fixture coupon', type: 'percentage', value: 10,
    allowed_users: [buyer], max_total_usage: 1, max_usage_per_user: 1 });
  const trainerQuote = await finance.quote(buyer, { kind: 'TRAINER_SERVICE', trainerId: trainer, serviceType: 'training', paymentMethod: 'wallet' });
  assert.equal(trainerQuote.final_amount, 2000000); // editor stores 200,000 tomans
  const sale = await finance.checkout(buyer, { kind: 'TRAINER_SERVICE', trainerId: trainer, serviceType: 'training', paymentMethod: 'wallet',
    requestKey: key(), discountCode: discount.code, originalAmount: 1 });
  assert.equal(sale.amount, 1800000);
  await denied(() => finance.checkout(buyer, { kind: 'COACH_PLAN', sku: 'coach_pro', paymentMethod: 'wallet', requestKey: key(), discountCode: discount.code }));
  await denied(() => finance.deliver(stranger, sale.subscription_id, { programId: program.id }));
  const delivered = await prisma.workoutProgram.create({ data: { athleteId: buyer, trainerId: trainer, title: 'Trainer delivery fixture', clientDocument: { sent_at: new Date().toISOString() } } });
  await finance.deliver(trainer, sale.subscription_id, { programId: delivered.id });
  const purchase = await prisma.trainerPurchase.findUniqueOrThrow({ where: { id: sale.subscription_id } });
  assert.equal((await finance.earnings(trainer, trainer)).withdrawable, 0);
  await prisma.trainerPurchase.update({ where: { id: purchase.id }, data: { editableUntil: new Date(Date.now() - 2000), releaseAt: new Date(Date.now() - 1000) } });
  const released = await finance.earnings(trainer, trainer);
  assert.equal(released.withdrawable, purchase.trainerAmountRial);
  await finance.earnings(trainer, trainer);
  assert.equal((await prisma.trainerFinanceAccount.findUniqueOrThrow({ where: { userId: trainer } })).balanceRial, purchase.trainerAmountRial);
  console.log('PASS: single coupon use, toman/rial boundary, owned delivery, hold and exactly-once escrow release');

  const payout = await finance.createPayout(trainer, { requestKey: key(), amount: 100000, card_number: '6037991234567890', card_owner_name: 'Fixture' });
  assert.equal((await finance.earnings(trainer, trainer)).withdrawable, purchase.trainerAmountRial - 100000);
  await denied(() => finance.payoutAction(buyer, payout.request_id, { action: 'approve' }));
  await finance.payoutAction(admin, payout.request_id, { action: 'approve', penalty_amount: 10000, penalty_reason: 'Fixture approved deduction' });
  await denied(() => finance.payoutAction(admin, payout.request_id, { action: 'complete' }));
  await Promise.all([finance.payoutAction(admin, payout.request_id, { action: 'complete', reference: `fixture-${suffix}` }),
    finance.payoutAction(admin, payout.request_id, { action: 'complete', reference: `fixture-${suffix}` })]);
  assert.equal((await prisma.trainerFinanceAccount.findUniqueOrThrow({ where: { userId: trainer } })).balanceRial, purchase.trainerAmountRial - 100000);
  assert.equal((await prisma.financePayout.findUniqueOrThrow({ where: { id: payout.request_id } })).finalRial, 90000);
  const transferKey = key();
  await Promise.all([finance.transferEarnings(trainer, { amount: 100000, requestKey: transferKey }), finance.transferEarnings(trainer, { amount: 100000, requestKey: transferKey })]);
  assert.equal((await prisma.wallet.findUniqueOrThrow({ where: { userId: trainer } })).balance, 10000);
  console.log('PASS: payout reservation, bank-reference validation, duplicate completion and duplicate earnings transfer');

  const topup = await finance.checkout(buyer, { kind: 'WALLET_TOPUP', paymentMethod: 'direct', amountRial: 100000, requestKey: key() });
  const topupBefore = (await prisma.wallet.findUniqueOrThrow({ where: { userId: buyer } })).balance;
  await Promise.all([finance.verify(buyer, topup.transaction_id, topup.trackId), finance.verify(buyer, topup.transaction_id, topup.trackId)]);
  assert.equal((await prisma.wallet.findUniqueOrThrow({ where: { userId: buyer } })).balance, topupBefore + 10000);
  const bad = await finance.checkout(buyer, { kind: 'WALLET_TOPUP', paymentMethod: 'direct', amountRial: 100000, requestKey: key() });
  gatewayPayments.get(bad.trackId).amount = 1;
  await denied(() => finance.verify(buyer, bad.transaction_id, bad.trackId));
  const refundBefore = (await prisma.wallet.findUniqueOrThrow({ where: { userId: buyer } })).balance;
  await Promise.all([finance.refund(admin, paid.id, 'Fixture refund'), finance.refund(admin, paid.id, 'Fixture refund')]);
  assert.equal((await prisma.wallet.findUniqueOrThrow({ where: { userId: buyer } })).balance, refundBefore + paid.amountRial / 10);
  console.log('PASS: duplicate gateway verification, amount mismatch rejection and duplicate refund');

  const freeKeys = Array.from({ length: 4 }, key);
  const free = await Promise.allSettled(freeKeys.map(requestKey => finance.consumeFeature(stranger, { feature: 'progress_analysis', requestKey })));
  assert.equal(free.filter(r => r.status === 'fulfilled').length, 3);
  assert.equal((await prisma.featureUsage.findFirstOrThrow({ where: { userId: stranger, feature: 'progress_analysis', usageType: 'total' } })).count, 3);
  const usedKey = freeKeys[free.findIndex(r => r.status === 'fulfilled')];
  await finance.consumeFeature(stranger, { feature: 'progress_analysis', requestKey: usedKey });
  const cloud = await Promise.allSettled([finance.authorizeProgressCloud(stranger, usedKey), finance.authorizeProgressCloud(stranger, usedKey)]);
  assert.equal(cloud.filter(r => r.status === 'fulfilled').length, 1);
  await denied(() => finance.authorizeProgressCloud(buyer, usedKey));
  console.log('PASS: three free analyses under concurrency, idempotent usage, one cloud call per owned attempt');

  const price = (await catalog.price(prisma, 'coach_pro')).price_rial;
  await resources.walletAdmin(admin, stranger, { mode: 'set', amount: price, requestKey: key(), reason: 'Fixture isolated budget' });
  const competing = await Promise.allSettled([1, 2].map(() => finance.checkout(stranger, { kind: 'COACH_PLAN', sku: 'coach_pro', paymentMethod: 'wallet', requestKey: key() })));
  assert.equal(competing.filter(r => r.status === 'fulfilled').length, 1);
  assert.equal((await prisma.wallet.findUniqueOrThrow({ where: { userId: stranger } })).balance, 0);
  await resources.walletAdmin(admin, stranger, { mode: 'credit', amount: price, requestKey: key(), reason: 'Fixture frozen wallet' });
  await resources.walletAdmin(admin, stranger, { mode: 'freeze', requestKey: key(), reason: 'Fixture freeze' });
  await denied(() => finance.checkout(stranger, { kind: 'COACH_PLAN', paymentMethod: 'wallet', requestKey: key() }));
  assert.equal((await prisma.wallet.findUniqueOrThrow({ where: { userId: stranger } })).balance, price / 10);
  console.log('PASS: competing distinct purchases cannot overspend, frozen wallet cannot pay');

  const pack = await finance.checkout(buyer, { kind: 'TRAINER_SERVICE', trainerId: trainer, serviceType: 'package', paymentMethod: 'wallet', requestKey: key() });
  const packWorkout = await prisma.workoutProgram.create({ data: { athleteId: buyer, trainerId: trainer, title: 'Package workout fixture', clientDocument: { sent_at: new Date().toISOString() } } });
  const packMeal = await prisma.mealPlan.create({ data: { athleteId: buyer, trainerId: trainer, title: 'Package meal fixture', clientDocument: { sent_at: new Date().toISOString() } } });
  await finance.deliver(trainer, pack.subscription_id, { programId: packWorkout.id });
  assert.equal((await prisma.trainerPurchase.findUniqueOrThrow({ where: { id: pack.subscription_id } })).programSentAt, null);
  await finance.deliver(trainer, pack.subscription_id, { programId: packMeal.id, programKind: 'food' });
  const packSent = await prisma.trainerPurchase.findUniqueOrThrow({ where: { id: pack.subscription_id } });
  assert.ok(packSent.programSentAt);
  await finance.deliver(trainer, pack.subscription_id, { programId: packWorkout.id });
  assert.equal((await prisma.trainerPurchase.findUniqueOrThrow({ where: { id: pack.subscription_id } })).releaseAt.getTime(), packSent.releaseAt.getTime());
  const consult = await finance.checkout(buyer, { kind: 'TRAINER_SERVICE', trainerId: trainer, serviceType: 'consulting', paymentMethod: 'wallet', requestKey: key() });
  await denied(() => finance.purchaseAction(trainer, consult.subscription_id, { action: 'first_usage' }));
  await denied(() => finance.purchaseAction(trainer, consult.subscription_id, { action: 'complete' }));
  await finance.purchaseAction(buyer, consult.subscription_id, { action: 'first_usage' });
  assert.ok((await prisma.trainerPurchase.findUniqueOrThrow({ where: { id: consult.subscription_id } })).programSentAt);
  await finance.refund(admin, consult.transaction_id, 'Fixture cancellation');
  await denied(() => finance.purchaseAction(buyer, consult.subscription_id, { action: 'first_usage' }));
  console.log('PASS: package requires both deliveries, delivery clock never resets, consultation needs buyer confirmation, refunded service stays cancelled');

  const renewal1 = await finance.checkout(buyer, { kind: 'PROGRAM_RENEWAL', programId: delivered.id, paymentMethod: 'wallet', requestKey: key() });
  const expiry1 = (await prisma.workoutProgram.findUniqueOrThrow({ where: { id: delivered.id } })).endDate;
  const renewal2 = await finance.checkout(buyer, { kind: 'PROGRAM_RENEWAL', programId: delivered.id, paymentMethod: 'wallet', requestKey: key() });
  assert.equal(renewal1.amount, 1000000);
  assert.equal(renewal2.amount, renewal1.amount);
  const expiry2 = (await prisma.workoutProgram.findUniqueOrThrow({ where: { id: delivered.id } })).endDate;
  assert.equal(expiry2 - expiry1, 33 * 86400000);
  await finance.refund(admin, renewal1.transaction_id, 'Fixture renewal refund');
  assert.equal((await prisma.workoutProgram.findUniqueOrThrow({ where: { id: delivered.id } })).endDate.getTime(), expiry1.getTime());
  console.log('PASS: repeated renewal retains full base price, extends by 33 days, refund removes only its extension');

  const late = await finance.checkout(buyer, { kind: 'COACH_PLAN', paymentMethod: 'direct', requestKey: key() });
  await prisma.financeOrder.update({ where: { id: late.transaction_id }, data: { expiresAt: new Date(Date.now() - 1000) } });
  const lateBefore = (await prisma.wallet.findUniqueOrThrow({ where: { userId: buyer } })).balance;
  const lateResult = await finance.verify(buyer, late.transaction_id);
  assert.equal(lateResult.status, 'refunded');
  await finance.verify(buyer, late.transaction_id);
  assert.equal((await prisma.wallet.findUniqueOrThrow({ where: { userId: buyer } })).balance, lateBefore + late.amount / 10);
  console.log('PASS: late gateway payment returns to wallet exactly once');
  const chatKey = key();
  for (let i = 0; i < 4; i++) await finance.authorizeCoachChat(stranger, chatKey);
  await denied(() => finance.authorizeCoachChat(stranger, chatKey));
  for (let i = 1; i < 10; i++) await finance.authorizeCoachChat(stranger, key());
  await denied(() => finance.authorizeCoachChat(stranger, key()));
  console.log('PASS: ten daily free chat turns on server, four bounded tool rounds per turn');
  const delayed = await finance.checkout(buyer, { kind: 'TRAINER_SERVICE', trainerId: trainer, serviceType: 'training', paymentMethod: 'wallet', requestKey: key() });
  await prisma.trainerPurchase.update({ where: { id: delayed.subscription_id }, data: { createdAt: new Date(Date.now() - 4 * 86400000) } });
  const latePrograms = await resources.list(trainer, 'trainer_subscriptions', { trainer_id: trainer, program_status: 'delayed', status_in: '["paid","active"]' });
  assert.ok(latePrograms.some(r => r.id === delayed.subscription_id));
  await prisma.trainerPurchase.update({ where: { id: delayed.subscription_id }, data: { expiryDate: new Date(Date.now() - 1000) } });
  const expired = await resources.list(buyer, 'trainer_subscriptions', { user_id: buyer, status: 'expired' });
  assert.ok(expired.some(r => r.id === delayed.subscription_id));
  console.log('PASS: trainer request filters reflect server-derived delayed and expired states');
}
async function cleanup() {
  const own = { in: ids };
  await prisma.financeAudit.deleteMany({ where: { OR: [{ actorId: own }, { userId: own }] } });
  await prisma.financePayout.deleteMany({ where: { trainerId: own } });
  await prisma.trainerPurchase.deleteMany({ where: { userId: own } });
  await prisma.financeSubscription.deleteMany({ where: { userId: own } });
  await prisma.financeOrder.deleteMany({ where: { userId: own } });
  await prisma.financeDiscount.deleteMany({ where: { createdBy: own } });
  await prisma.trainerFinanceAccount.deleteMany({ where: { userId: own } });
  await prisma.featureUsage.deleteMany({ where: { userId: own } });
  await prisma.user.deleteMany({ where: { id: own } });
}
main().catch(error => { console.error(error.message); process.exitCode = 1; }).finally(async () => {
  try { await cleanup(); } finally { await prisma.$disconnect(); }
});
