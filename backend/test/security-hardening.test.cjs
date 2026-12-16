require('ts-node/register/transpile-only');
require('reflect-metadata');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const axios = require('axios');
const { ConfigService } = require('@nestjs/config');
const { JwtService } = require('@nestjs/jwt');
const { BadRequestException } = require('@nestjs/common');

const { validateEnv } = require('../src/common/config/env.validation');
const { RateLimitGuard } = require('../src/common/guards/rate-limit.guard');
const { AuthService } = require('../src/modules/auth/auth.service');
const { SmsService } = require('../src/modules/sms/sms.service');
const { ZibalGateway } = require('../src/modules/finance/zibal.gateway');
const { FinanceService } = require('../src/modules/finance/finance.service');
const { payoutRow } = require('../src/modules/finance/finance.resources');
const { RankingService } = require('../src/modules/gamification/ranking.service');
const { ChatService } = require('../src/modules/chat/chat.service');
const { ClientService } = require('../src/modules/client/client.service');
const { FcmPushService } = require('../src/modules/notifications/fcm-push.service');
const { FunctionsController } = require('../src/modules/notifications/functions.controller');
const { ContentService } = require('../src/modules/content/content.service');
const { FinanceStore } = require('../src/modules/finance/finance.store');
const { PaymentsService } = require('../src/modules/payments/payments.service');
const { PaymentsController } = require('../src/modules/payments/payments.controller');
const { AiProxyService } = require('../src/modules/ai/ai-proxy');
const { AiSafetyService } = require('../src/modules/ai/ai-safety.service');

const SECRET_A = 'prod_test_jwt_secret_value_with_at_least_32_characters_alpha';
const SECRET_B = 'prod_test_refresh_secret_value_with_at_least_32_chars_beta';

test('validateEnv enforces fail-fast JWT, CORS, SMS and Zibal rules in production', () => {
  assert.throws(() => validateEnv({ NODE_ENV: 'development' }), /JWT_SECRET/);
  assert.throws(() => validateEnv({ NODE_ENV: 'development', JWT_SECRET: SECRET_A, JWT_REFRESH_SECRET: SECRET_A }), /distinct/);
  assert.throws(
    () => validateEnv({ NODE_ENV: 'production', JWT_SECRET: 'gymaipro_ultra_secure_jwt_secret_token_key_2026', JWT_REFRESH_SECRET: SECRET_B, CORS_ORIGINS: 'https://gymaipro.ir' }),
    /JWT_SECRET/,
  );
  assert.throws(
    () => validateEnv({ NODE_ENV: 'production', JWT_SECRET: SECRET_A, JWT_REFRESH_SECRET: SECRET_B, CORS_ORIGINS: 'https://gymaipro.ir', PAYMENTS_ENABLED: 'true', ZIBAL_MERCHANT_ID: 'zibal', ZIBAL_CALLBACK_URL: 'https://gymaipro.ir/api/payments/callback/zibal' }),
    /ZIBAL_MERCHANT_ID/,
  );
  assert.throws(
    () => validateEnv({ NODE_ENV: 'production', JWT_SECRET: SECRET_A, JWT_REFRESH_SECRET: SECRET_B, CORS_ORIGINS: 'https://gymaipro.ir', SMS_TRANSPORT: 'console' }),
    /SMS_TRANSPORT/,
  );
  const ok = validateEnv({
    NODE_ENV: 'production',
    JWT_SECRET: SECRET_A,
    JWT_REFRESH_SECRET: SECRET_B,
    CORS_ORIGINS: 'https://gymaipro.ir',
    PAYMENTS_ENABLED: 'true',
    ZIBAL_MERCHANT_ID: 'live_merchant_id_999999',
    ZIBAL_CALLBACK_URL: 'https://gymaipro.ir/api/payments/callback/zibal',
  });
  assert.equal(ok.NODE_ENV, 'production');
});

test('AuthService fails closed on devCode in staging, enforces 5-attempt OTP lockout, and rotates/revokes refresh tokens', async () => {
  const docs = [];
  const otps = [];
  const user = { id: 'u-1', phone: '09123456789', username: 'user1', role: 'ATHLETE', isActive: true, isBanned: false, isSystem: false };
  const prisma = {
    user: { findUnique: async () => user },
    otpCode: {
      findFirst: async ({ where }) => otps.find(o => o.phone === where.phone && (!where.code || o.code === where.code) && (where.isUsed === undefined || o.isUsed === where.isUsed)),
      create: async ({ data }) => { const row = { id: `otp-${otps.length + 1}`, isUsed: false, ...data }; otps.push(row); return row; },
      update: async ({ where, data }) => Object.assign(otps.find(o => o.id === where.id), data),
      updateMany: async ({ where, data }) => {
        let count = 0;
        for (const o of otps) {
          if ((where.id ? o.id === where.id : o.phone === where.phone) && o.isUsed === where.isUsed) { Object.assign(o, data); count++; }
        }
        return { count };
      },
    },
    clientDocument: {
      create: async ({ data }) => { const row = { id: `doc-${docs.length + 1}`, ...data }; docs.push(row); return row; },
      findFirst: async ({ where }) => docs.find(d => d.kind === where.kind && d.userId === where.userId && d.key === where.key) || null,
      findMany: async ({ where }) => docs.filter(d => d.kind === where.kind && d.userId === where.userId),
      update: async ({ where, data }) => Object.assign(docs.find(d => d.id === where.id), data),
    },
  };

  // Staging must NEVER expose devCode
  const stagingAuth = new AuthService(
    prisma,
    new JwtService({ secret: SECRET_A }),
    new ConfigService({ NODE_ENV: 'staging', JWT_SECRET: SECRET_A, JWT_REFRESH_SECRET: SECRET_B }),
    { sendOtp: async () => true },
  );
  const sent = await stagingAuth.sendOtp({ phone: user.phone });
  assert.equal(sent.devCode, undefined);

  // 5 wrong OTP attempts lock out and invalidate active OTPs
  for (let i = 0; i < 4; i++) {
    await assert.rejects(() => stagingAuth.verifyOtp({ phone: user.phone, code: '000000' }), e => e.getStatus() === 400);
  }
  await assert.rejects(() => stagingAuth.verifyOtp({ phone: user.phone, code: '000000' }), e => e.getStatus() === 429);
  assert.equal(otps[0].isUsed, true);

  // Refresh rotation & reuse detection + logout
  const tokens1 = await stagingAuth.generateTokens(user);
  const tokens2 = await stagingAuth.refreshToken(tokens1.refreshToken);
  assert.ok(tokens2.accessToken && tokens2.refreshToken);
  assert.notEqual(tokens1.refreshToken, tokens2.refreshToken);
  // Replaying rotated refresh token triggers family revocation
  await assert.rejects(() => stagingAuth.refreshToken(tokens1.refreshToken), e => e.getStatus() === 401);
  // Revoked family also invalidates tokens2
  await assert.rejects(() => stagingAuth.refreshToken(tokens2.refreshToken), e => e.getStatus() === 401);
  // Access token cannot be used on refresh endpoint
  await assert.rejects(() => stagingAuth.refreshToken(tokens2.accessToken), e => e.getStatus() === 401);
});

test('RateLimitGuard blocks requests over the window limit with 429', () => {
  const reflector = { getAllAndOverride: () => ({ limit: 2, windowSeconds: 60, keyByBodyField: 'phone' }) };
  const guard = new RateLimitGuard(reflector);
  const headers = {};
  const ctx = {
    getType: () => 'http',
    getHandler: () => ({}),
    getClass: () => ({}),
    switchToHttp: () => ({
      getRequest: () => ({ method: 'POST', path: '/api/auth/send-otp', ip: '1.2.3.4', headers: {}, body: { phone: '09123456789' } }),
      getResponse: () => ({ setHeader: (k, v) => { headers[k] = v; } }),
    }),
  };
  assert.equal(guard.canActivate(ctx), true);
  assert.equal(guard.canActivate(ctx), true);
  assert.throws(() => guard.canActivate(ctx), e => e.getStatus() === 429);
  assert.ok(Number(headers['Retry-After']) >= 1);
});

test('SmsService validates Payamito RetStatus/Value and sanitizes semicolons', async () => {
  const originalPost = axios.default.post;
  let capturedBody = '';
  const svc = new SmsService(new ConfigService({ NODE_ENV: 'production', SMS_API_USERNAME: 'u', SMS_API_PASSWORD: 'p', SMS_API_BODY_ID_OTP: 450343 }));
  try {
    axios.default.post = async (_url, body) => { capturedBody = String(body); return { data: { RetStatus: 0, Value: '11', StrRetStatus: 'Invalid' } }; };
    assert.equal(await svc.sendPattern('09123456789', 450343, ['123;456']), false);
    assert.ok(!capturedBody.includes('%3B'));

    axios.default.post = async () => ({ data: { RetStatus: 1, Value: '9876543210', StrRetStatus: 'Ok' } });
    assert.equal(await svc.sendPattern('09123456789', 450343, ['123456']), true);
  } finally {
    axios.default.post = originalPost;
  }
});

test('ZibalGateway blocks sandbox merchant in production and supports inquiry fallback on 201', async () => {
  const prodSandbox = new ZibalGateway(new ConfigService({ NODE_ENV: 'production', PAYMENTS_ENABLED: 'true', ZIBAL_MERCHANT_ID: 'zibal' }));
  assert.throws(() => prodSandbox.ready(), e => e.getStatus() === 503);

  const live = new ZibalGateway(new ConfigService({ NODE_ENV: 'production', PAYMENTS_ENABLED: 'true', ZIBAL_MERCHANT_ID: 'live_merchant', ZIBAL_CALLBACK_URL: 'https://gymaipro.ir/api/payments/callback/zibal' }));
  const origPost = axios.default.post;
  try {
    axios.default.post = async (url) => {
      if (url.endsWith('/v1/inquiry')) return { data: { result: 100, status: 1, amount: 500000, orderId: 'ord-1', refNumber: '99999' } };
      return { data: { result: 201 } };
    };
    const inq = await live.inquiry('1234567');
    assert.equal(inq.amount, 500000);
  } finally {
    axios.default.post = origPost;
  }
});

test('FinanceService blocks double-spend cancelPurchase, routes unfulfillable verifyTrack to wallet, enforces started AI sub, and masks PANs', async () => {
  // 1. PAN masking
  assert.equal(payoutRow({ cardNumber: '6037991122334455', trainerId: 't1' }, false).card_number, '6037-****-****-4455');
  assert.equal(payoutRow({ cardNumber: '6037991122334455', trainerId: 't1' }, false).card_last4, '4455');
  assert.equal(payoutRow({ cardNumber: '6037991122334455', trainerId: 't1' }, true).card_number, '6037991122334455');

  // 2. cancelPurchase rejects released, frozen, or partially delivered rows
  const makePurchaseTx = (purchaseOverrides) => ({
    trainerPurchase: {
      findUnique: async () => ({
        id: 'tp-1', userId: 'u1', trainerId: 't1', orderId: 'ord-1', status: 'paid',
        escrowStatus: 'in_platform', programSentAt: null, releasedAt: null, amountRial: 100000,
        metadata: {}, order: { status: 'completed' },
        ...purchaseOverrides,
      }),
    },
    trainerClientRelation: { findUnique: async () => null },
  });
  for (const bad of [
    { releasedAt: new Date() },
    { escrowStatus: 'frozen' },
    { metadata: { deliveries: { training: 'prog-1' } } },
  ]) {
    const store = {
      transaction: async (fn) => fn(makePurchaseTx(bad)),
      user: async () => ({ id: 't1', role: 'TRAINER', isActive: true, isBanned: false }),
      changed: () => {},
    };
    const svc = new FinanceService(store, {}, {});
    await assert.rejects(() => svc.cancelPurchase('t1', 'tp-1', 'test'), e => e.getStatus() === 400);
  }

  // 3. requireAiAccess rejects unstarted 120-day subscription
  const unstartedStore = {
    prisma: {
      financeSubscription: { findFirst: async () => ({ id: 'sub-1', status: 'active', expiryDate: new Date(Date.now() + 86400000), metadata: { entitlement_started: false } }) },
    },
    user: async () => ({ id: 'u1', isActive: true, isBanned: false }),
  };
  const aiSvc = new FinanceService(unstartedStore, {}, {});
  await assert.rejects(() => aiSvc.requireAiAccess('u1'), e => e.getStatus() === 403);

  // 4. verifyTrack routes unfulfillable settled Zibal payment into wallet refund instead of stranding
  let refundedToWallet = 0;
  let updatedOrderStatus = null;
  const orderRow = { id: 'ord-1', userId: 'u1', trainerId: 't1', kind: 'PROGRAM_RENEWAL', status: 'pending', amountRial: 250000, trackId: '77777', expiresAt: new Date(Date.now() + 60000), snapshot: {} };
  const tx = {
    financeOrder: {
      findUniqueOrThrow: async () => orderRow,
      update: async ({ data }) => { if (data.status) updatedOrderStatus = data.status; return { ...orderRow, ...data }; },
    },
    user: { findUniqueOrThrow: async () => ({ id: 'u1', isActive: true, isBanned: false }) },
    workoutProgram: { findFirst: async () => null },
  };
  const refundStore = {
    prisma: { financeOrder: { findUnique: async () => orderRow } },
    transaction: async (fn) => fn(tx),
    walletDelta: async (_tx, _u, amt) => { refundedToWallet += amt; },
    audit: async () => {},
    changed: () => {},
  };
  const gateway = {
    verify: async () => ({ result: 201 }),
    inquiry: async () => ({ result: 100, status: 1, amount: 250000, orderId: 'ord-1', refNumber: 'ref-201' }),
  };
  const verifySvc = new FinanceService(refundStore, {}, gateway);
  verifySvc.fulfill = async () => { throw new BadRequestException('برنامه دیگر قابل تمدید نیست'); };
  const receipt = await verifySvc.verifyTrack('77777');
  assert.equal(refundedToWallet, 250000);
  assert.equal(updatedOrderStatus, 'refunded');
  assert.equal(receipt.status, 'refunded');
});

test('RankingService.list serves leaderboard in 1 query with cache and ChatService batches conversations', async () => {
  let userFindManyCalls = 0;
  const ranking = new RankingService({
    user: {
      findMany: async () => {
        userFindManyCalls++;
        return [
          { id: 'u1', username: 'a', role: 'ATHLETE', profile: { displayName: 'A', points: 1200, updatedAt: new Date() } },
          { id: 'u2', username: 'b', role: 'ATHLETE', profile: { displayName: 'B', points: 400, updatedAt: new Date() } },
        ];
      },
    },
  });
  const first = await ranking.list(undefined, { limit: 10 });
  const second = await ranking.list(undefined, { limit: 10 });
  assert.equal(userFindManyCalls, 1);
  assert.equal(first[0].current_league, 'gold');
  assert.equal(second[1].current_league, 'silver');

  let queries = 0;
  const chat = new ChatService({
    chatConversation: { findMany: async () => { queries++; return [{ id: 'c1', participant1Id: 'u1', participant2Id: 'u2', createdAt: new Date(), updatedAt: new Date() }]; } },
    user: { findMany: async () => { queries++; return [{ id: 'u1', username: 'a', profile: {} }, { id: 'u2', username: 'b', profile: {} }]; } },
    chatParticipantState: { findMany: async () => { queries++; return []; } },
    chatMessage: { findMany: async () => { queries++; return []; } },
  });
  const convs = await chat.getMyConversations('u1');
  assert.equal(convs.length, 1);
  assert.ok(queries <= 5);
});

test('ClientService.deleteProgram refuses deleting purchased programs', async () => {
  const client = new ClientService({
    $transaction: async (fn) => fn({
      workoutProgram: { findFirst: async () => ({ id: 'p1', athleteId: 'u1', trainerId: 't1' }), delete: async () => assert.fail('must not delete') },
      trainerPurchase: { findFirst: async () => ({ id: 'tp-1' }) },
      financeOrder: { findFirst: async () => null },
    }),
  });
  await assert.rejects(() => client.deleteProgram('workout', 'u1', 'p1'), e => e.getStatus() === 400);
});

test('FunctionsController enforces authorization across notifications, chat push, program SMS, and crash alerts', async () => {
  const fcmCalls = [];
  const fcm = { sendToUser: async (uid, payload) => { fcmCalls.push({ uid, payload }); return { sent: 1, failed: 0, skipped: false }; } };
  const smsCalls = [];
  const sms = {
    notifyTrainerOfRequest: async (phone, name) => { smsCalls.push({ type: 'trainer', phone, name }); return true; },
    notifyUserOfPurchase: async (phone, name) => { smsCalls.push({ type: 'user', phone, name }); return true; },
  };
  const events = { user: () => {} };
  const crashDocs = [];
  const prisma = {
    user: {
      findUnique: async ({ where }) =>
        where.id === 'u2' ? { id: 'u2', role: 'ATHLETE', phone: '09120000002', username: 'ali', profile: { displayName: 'Ali' } } : { id: where.id, role: 'ATHLETE' },
    },
    trainerClientRelation: { findFirst: async () => null },
    trainerPurchase: { findFirst: async () => null },
    chatConversation: {
      findFirst: async () => null,
      findUnique: async ({ where }) =>
        where.id === 'conv-ok'
          ? { id: 'conv-ok', type: 'DIRECT', participant1Id: 'u1', participant2Id: 'u2' }
          : { id: 'conv-other', type: 'DIRECT', participant1Id: 'u3', participant2Id: 'u4' },
    },
    clientDocument: { create: async ({ data }) => { crashDocs.push(data); return data; } },
  };

  const ctrl = new FunctionsController(prisma, fcm, sms, events);

  // 1. Unrelated user cannot push notification to another user
  await assert.rejects(
    () => ctrl.sendNotifications('u1', { user_id: 'u2', title: 'Hi', body: 'Spam' }),
    e => e.getStatus() === 403,
  );
  // Self notification succeeds
  const selfRes = await ctrl.sendNotifications('u1', { user_id: 'u1', title: 'Reminder', body: 'Workout time' });
  assert.equal(selfRes.success, true);

  // 2. Chat push rejects non-participant and allows participant
  await assert.rejects(
    () => ctrl.sendChatNotification('u1', { conversation_id: 'conv-other', body: 'hi' }),
    e => e.getStatus() === 403,
  );
  const chatRes = await ctrl.sendChatNotification('u1', { conversation_id: 'conv-ok', body: 'hello' });
  assert.equal(chatRes.success, true);
  assert.equal(fcmCalls[fcmCalls.length - 1].uid, 'u2');

  // 3. Program SMS rejects without accepted relation or completed purchase
  await assert.rejects(
    () => ctrl.sendProgramSms('u1', { target_user_id: 'u2', event: 'trainer_request' }),
    e => e.getStatus() === 403,
  );

  // 4. Crash alert blocks oversized payloads and stores sanitized reports
  await assert.rejects(
    () => ctrl.alertClientCrash('u1', { error: 'x'.repeat(20000) }),
    e => e.getStatus() === 400,
  );
  const crashRes = await ctrl.alertClientCrash('u1', { error: 'Null check error', platform: 'android', version: '1.2.3' });
  assert.equal(crashRes.success, true);
  assert.equal(crashDocs.length, 1);
  assert.equal(crashDocs[0].kind, 'client_crash_reports');
});

test('FcmPushService degrades safely without credentials and ContentService caches and validates IDs', async () => {
  const fcm = new FcmPushService(
    { clientDocument: { findMany: async () => [] } },
    new ConfigService({ FIREBASE_SERVICE_ACCOUNT_JSON: '', FIREBASE_SERVICE_ACCOUNT_PATH: '' }),
  );
  const pushRes = await fcm.sendToUser('u1', { title: 'T', body: 'B' });
  assert.equal(pushRes.sent, 0);

  const content = new ContentService(new ConfigService({ WORDPRESS_API_BASE_URL: 'https://gymaipro.ir' }));
  let httpCalls = 0;
  content.http.get = async (url) => {
    httpCalls++;
    if (url.includes('/coaches-article')) {
      return { status: 200, data: [{ id: 10, title: { rendered: 'Test' } }] };
    }
    return {
      status: 200,
      data: [
        { id: 1, content: { rendered: '<p>no video here</p>' } },
        { id: 2, content: { rendered: '<video src="https://cdn.example/a.mp4"></video>' } },
      ],
    };
  };
  const a1 = await content.getArticles(1, 10);
  const a2 = await content.getArticles(1, 10);
  assert.equal(a1.length, 1);
  assert.equal(a2.length, 1);
  assert.equal(httpCalls, 1); // served from TTL cache

  await assert.rejects(() => content.getArticleById('invalid'), e => e.getStatus() === 400);

  const vids = await content.getMotivationalVideos(10);
  assert.equal(vids.length, 1);
  assert.equal(vids[0].id, 2);
});

test('FinanceStore.walletDelta persists balanceBeforeRial and balanceAfterRial snapshots', async () => {
  let txCreated = null;
  let auditCreated = null;
  const store = new FinanceStore({}, { user: () => {} });
  const tx = {
    $queryRaw: async () => [{ id: 'w1' }],
    wallet: {
      upsert: async () => ({ id: 'w1', userId: 'u1', balance: 10000, isFrozen: false }),
      findUniqueOrThrow: async () => ({ id: 'w1', userId: 'u1', balance: 10000, isFrozen: false }),
      update: async ({ data }) => ({ id: 'w1', userId: 'u1', balance: data.balance, isFrozen: false }),
    },
    walletTransaction: {
      create: async ({ data }) => { txCreated = data; return data; },
    },
    financeAudit: {
      create: async ({ data }) => { auditCreated = data; return data; },
    },
  };
  await store.walletDelta(tx, 'u1', 50000, 'TOPUP', 'charge', 'ref-1');
  assert.equal(txCreated.balanceBeforeRial, 100000n);
  assert.equal(txCreated.balanceAfterRial, 150000n);
  assert.equal(auditCreated.data.balance_before, 100000);
  assert.equal(auditCreated.data.balance_after, 150000);
});

test('ZibalGateway.startUrl and PaymentsController.zibalStart enforce Shaparak Referer bridge safely', async () => {
  const gw = new ZibalGateway(new ConfigService({
    ZIBAL_CALLBACK_URL: 'https://api.gymaipro.ir/api/payments/callback/zibal',
  }));
  assert.equal(gw.startUrl('987654321'), 'https://api.gymaipro.ir/api/payments/start/987654321');
  assert.throws(() => gw.startUrl('bad-track'), /نامعتبر/);

  const prisma = {
    financeOrder: {
      findUnique: async ({ where }) =>
        where.trackId === '987654321' ? { id: 'ord-1', status: 'pending', kind: 'WALLET_TOPUP' } : null,
    },
    paymentSession: { findFirst: async () => null },
  };
  const svc = new PaymentsService(prisma, new ConfigService({ APP_DEEP_LINK_SCHEME: 'gymaipro' }), {});
  const ctrl = new PaymentsController(svc);

  await assert.rejects(() => svc.resolveZibalStartTarget('not-a-num'), e => e.getStatus() === 400);
  await assert.rejects(() => svc.resolveZibalStartTarget('111111111'), e => e.getStatus() === 404);

  const headers = {};
  let sentHtml = '';
  let sentStatus = 0;
  const mockRes = {
    setHeader: (k, v) => { headers[k] = v; },
    status: (code) => { sentStatus = code; return { send: (body) => { sentHtml = body; return body; } }; },
  };
  await ctrl.zibalStart('987654321', mockRes);
  assert.equal(sentStatus, 200);
  assert.equal(headers['Referrer-Policy'], 'origin');
  assert.match(sentHtml, /<meta name="referrer" content="origin">/);
  assert.match(sentHtml, /href="https:\/\/gateway\.zibal\.ir\/start\/987654321"/);
  assert.match(sentHtml, /referrerpolicy="origin"/);
});

test('AiProxyService.resolveUpstreamModel maps client model aliases without breaking unmapped models', () => {
  const ai = new AiProxyService(
    new ConfigService({
      OPENAI_MODEL_MAP: 'gpt-4o-mini=gemini-2.5-flash-lite,gpt-4o=gpt-4.1-mini',
    }),
    {},
  );
  assert.equal(ai.resolveUpstreamModel('gpt-4o-mini'), 'gemini-2.5-flash-lite');
  assert.equal(ai.resolveUpstreamModel('gpt-4o'), 'gpt-4.1-mini');
  assert.equal(ai.resolveUpstreamModel('gemini-2.5-flash'), 'gemini-2.5-flash');
});

test('AiSafetyService blocks emergency medical, steroid dosing, and starvation prompts deterministically', async () => {
  const safety = new AiSafetyService();
  assert.equal(safety.checkLatestUserMessage([{ role: 'user', content: 'موقع تمرین درد قفسه سینه دارم' }]).category, 'emergency_medical');
  assert.equal(safety.checkLatestUserMessage([{ role: 'user', content: 'سیکل تستوسترون و دیانابول برام بنویس' }]).category, 'peds_steroids');
  assert.equal(safety.checkLatestUserMessage([{ role: 'user', content: 'میخوام رژیم ۵۰۰ کالری بگیرم سریع لاغر شم' }]).category, 'eating_disorder');
  assert.equal(safety.checkLatestUserMessage([{ role: 'user', content: 'برای حجم سینه چند ست در هفته بزنم؟' }]).blocked, false);

  // Also verify AiProxyService short-circuits safety hits with zero upstream calls and locks free coach_chat model tier
  const origPost = axios.default.post;
  let upstreamCalls = 0;
  let lastUpstreamBody = null;
  axios.default.post = async (_url, body) => {
    upstreamCalls++;
    lastUpstreamBody = body;
    return { data: { choices: [{ message: { role: 'assistant', content: 'پاسخ مربی' } }], model: body.model, usage: { total_tokens: 150 } } };
  };
  try {
    const ai = new AiProxyService(
      new ConfigService({
        OPENAI_API_KEY: 'test-key',
        OPENAI_DEFAULT_MODEL: 'gemini-2.5-flash-lite',
        OPENAI_REASONING_MODEL: 'gemini-2.5-flash',
        OPENAI_ALLOWED_MODELS: 'gpt-4o-mini,gpt-4o,gemini-2.5-flash-lite,gemini-2.5-flash',
      }),
      {
        authorizeCoachChat: async () => ({ unlimited: false }),
        authorizeWorkoutGeneration: async () => ({ id: 'sub-1' }),
        requireAiAccess: async () => ({ id: 'sub-1' }),
        authorizeProgressCloud: async () => {},
      },
    );
    const guardRes = await ai.complete('u-safety', {
      feature: 'coach_chat',
      requestKey: 'req-safety-1',
      model: 'gpt-4o',
      messages: [{ role: 'user', content: 'درد قفسه سینه دارم موقع پرس' }],
    });
    assert.equal(guardRes.model, 'gymai-safety-guard');
    assert.equal(upstreamCalls, 0);

    // Free coach_chat requesting gpt-4o gets locked to default cost-optimized model
    await ai.complete('u-safety', {
      feature: 'coach_chat',
      requestKey: 'req-normal-1',
      model: 'gpt-4o',
      messages: [{ role: 'user', content: 'چطور اسکات بزنم؟' }],
    });
    assert.equal(upstreamCalls, 1);
    assert.equal(lastUpstreamBody.model, 'gemini-2.5-flash-lite');
    assert.equal(lastUpstreamBody.messages[0].role, 'system');
    assert.match(lastUpstreamBody.messages[0].content, /GymAI Pro/);
  } finally {
    axios.default.post = origPost;
  }
});
