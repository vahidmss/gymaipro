require('ts-node/register/transpile-only');
require('reflect-metadata');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const axios = require('axios');
const { ConfigService } = require('@nestjs/config');
const { FinanceSessionGuard } = require('../src/modules/finance/finance-session.guard');
const { databasePage, cart, walletRials } = require('../src/modules/finance/finance.rules');
const { AiProxyService } = require('../src/modules/ai/ai-proxy');
const { AdminDataService } = require('../src/modules/admin/admin-data.service');

test('financial boundaries reject fractions and account-switch requests', () => {
  assert.equal(walletRials(123.4), 1234);
  assert.throws(() => cart({ kind: 'WALLET_TOPUP', amountRial: 10000.1, paymentMethod: 'direct' }));
  const guard = new FinanceSessionGuard();
  const context = expected => ({ switchToHttp: () => ({ getRequest: () => ({ user: { id: 'buyer' }, body: { expectedUserId: expected } }) }) });
  assert.equal(guard.canActivate(context('buyer')), true);
  assert.throws(() => guard.canActivate(context('other')));
  const page = databasePage({ trainer_id: 'trainer', status_in: '["paid","active"]', created_at_gte: '2026-01-01', limit: '1', offset: '10001' },
    { trainer_id: 'trainerId', status: 'status', created_at: 'createdAt', id: 'id' });
  assert.equal(page.skip, 10001);
  assert.equal(page.take, 1);
  assert.deepEqual(page.where.status, { in: ['paid', 'active'] });
  assert.ok(page.where.createdAt.gte instanceof Date);
  assert.throws(() => databasePage({ created_at_gte: 'invalid' }, { created_at: 'createdAt' }));
});

test('AI proxy preserves tool requests/results, session quota, and rejects unknown tools', async () => {
  const original = axios.default.post;
  const seen = [], authorized = [];
  const finance = { authorizeCoachChat: async (...args) => authorized.push(args), requireAiAccess: async () => {}, authorizeProgressCloud: async () => {} };
  const service = new AiProxyService(new ConfigService({ OPENAI_API_KEY: 'fixture-only-no-network', OPENAI_DEFAULT_MODEL: 'fixture-model' }), finance);
  const call = { id: 'call_fixture', type: 'function', function: { name: 'get_today_workout', arguments: '{}' } };
  axios.default.post = async (_url, body) => { seen.push(body); return { data: { choices: [{ message: seen.length === 1 ? { content: null, tool_calls: [call] } : { content: 'Fixture answer' } }], model: 'fixture-model' } }; };
  try {
    const input = { feature: 'coach_chat', requestKey: 'fixture-chat', model: 'fixture-model', messages: [{ role: 'user', content: 'Fixture' }], tools: [{ type: 'function', function: { name: 'get_today_workout' } }], tool_choice: 'auto' };
    const result = await service.complete('buyer', input);
    assert.equal(result.choices[0].message.tool_calls[0].id, 'call_fixture');
    await service.complete('buyer', { ...input, messages: [...input.messages, { role: 'assistant', content: null, tool_calls: [call] }, { role: 'tool', content: '{}', tool_call_id: call.id }] });
    assert.equal(seen[0].messages[0].role, 'system');
    assert.ok(seen[1].messages.some(m => m.role === 'tool' && m.tool_call_id === call.id));
    assert.equal(seen[0].stream, false);
    assert.equal(seen[0].feature, undefined);
    assert.deepEqual(authorized[0], ['buyer', 'fixture-chat', false]);
    assert.deepEqual(authorized[1], ['buyer', 'fixture-chat', true]);
    await assert.rejects(() => service.complete('buyer', { ...input, tools: [{ type: 'function', function: { name: 'delete_account' } }] }), e => e.getStatus() === 400);
  } finally { axios.default.post = original; }
});

test('admin broadcast resumes and deduplicates in memory without sending to real users', async () => {
  let document, notifications = [], changed = [], tail = Promise.resolve();
  const transaction = work => { const current = tail.then(() => work(db)); tail = current.catch(() => {}); return current; };
  const db = {
    $transaction: transaction, $queryRaw: async () => [],
    user: { findMany: async ({ where }) => (where.id?.in || ['mock-a', 'mock-b']).map(id => ({ id })) },
    clientDocument: {
      findUnique: async () => document, findFirst: async ({ where }) => document?.id === where.id ? document : null,
      create: async ({ data }) => document = { ...data, id: 'mock-job', createdAt: new Date() },
      update: async ({ data }) => document = { ...document, ...data },
    },
    notification: { createMany: async ({ data }) => { notifications.push(...data); return { count: data.length }; } },
  };
  const store = { prisma: db, transaction, admin: async actor => { if (actor !== 'mock-admin') throw Error('Forbidden'); }, changed: (...ids) => changed.push(...ids) };
  const service = new AdminDataService({ store }, {}, {});
  const input = { requestKey: 'fixture-job', title: 'Fixture', body: 'Only in memory', target_type: 'all' };
  await assert.rejects(() => service.broadcast('mock-buyer', input));
  await assert.rejects(() => service.broadcast('mock-admin', { ...input, target_type: 'role' }));
  const result = await service.broadcast('mock-admin', input);
  await service.broadcast('mock-admin', input);
  await service.processBroadcast('mock-admin', result.request_id);
  assert.equal(notifications.length, 2);
  assert.deepEqual(new Set(changed), new Set(['mock-a', 'mock-b']));
  assert.equal(result.push_sent, false);
  assert.equal(result.delivery, 'in_app');
  await assert.rejects(() => service.broadcast('mock-admin', { ...input, body: 'Changed payload' }));
});
