require('ts-node/register/transpile-only');
require('reflect-metadata');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { FinanceResources } = require('../src/modules/finance/finance.resources');

test('direct history filters by gateway in the database before pagination', async () => {
  const queries = [];
  const store = {
    user: async () => ({ role: 'ATHLETE' }),
    prisma: { financeOrder: { findMany: async query => { queries.push(query); return []; } } },
  };
  const resources = new FinanceResources(store, {}, {});
  await resources.list('buyer', 'payment_transactions', { user_id: 'buyer', payment_method: 'direct', limit: '10', offset: '20' });
  const query = queries[0];
  assert.equal(query.take, 10);
  assert.equal(query.skip, 20);
  assert.ok(query.where.AND.some(filter => filter.gateway === 'ZIBAL'));
  assert.deepEqual(query.where.AND[0], { OR: [{ userId: 'buyer' }, { trainerId: 'buyer' }] });
  await resources.list('buyer', 'payment_transactions', { payment_method: 'wallet' });
  assert.ok(queries[1].where.AND.some(filter => filter.gateway === 'WALLET'));
  await assert.rejects(() => resources.list('buyer', 'payment_transactions', { payment_method: 'invalid' }), error => error.getStatus() === 400);
  await assert.rejects(() => resources.list('buyer', 'payment_transactions', { user_id: 'other', payment_method: 'direct' }), error => error.getStatus() === 403);
  assert.equal(queries.length, 2);
});
