require('ts-node/register/transpile-only');
require('reflect-metadata');
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {ConfigService}=require('@nestjs/config');
const {JwtService}=require('@nestjs/jwt');
const {DEBUG_ACCOUNTS,localDebugAccountsEnabled,isLocalConsoleOtpEnabled,isLocalDebugAccount}=require('../src/modules/auth/debug-accounts');
const {seedDebugAccounts}=require('../scripts/seed-debug-accounts.cjs');
const {AuthService}=require('../src/modules/auth/auth.service');
const env={NODE_ENV:'development',SMS_TRANSPORT:'console',HOST:'127.0.0.1',DATABASE_URL:'postgresql://fixture:fixture@127.0.0.1:5432/GymAI'};
const devProdTunnelEnv={
  NODE_ENV:'development',
  HOST:'127.0.0.1',
  DATABASE_URL:'postgresql://gymaipro_app:fixture@127.0.0.1:5433/gymaipro?schema=public',
  CORS_ORIGINS:'https://gymaipro.ir,http://127.0.0.1:3001',
  SMS_TRANSPORT:'payamito',
  SMS_API_USERNAME:'live_user',
  PAYMENTS_ENABLED:'true',
  ZIBAL_CALLBACK_URL:'https://api.gymaipro.ir/api/payments/callback/zibal',
};

test('debug accounts are enabled in local dev (/GymAI and :5433 tunnel /gymaipro) and blocked in prod',()=>{
  const config=value=>new ConfigService(value);
  assert.equal(localDebugAccountsEnabled(config(env)),true);
  assert.equal(isLocalConsoleOtpEnabled(config(env)),true);

  // Local backend + server DB over SSH tunnel on port 5433 allows the 9 debug accounts,
  // while keeping generic console devCode strictly disabled for non-fixture phones.
  assert.equal(localDebugAccountsEnabled(config(devProdTunnelEnv)),true);
  assert.equal(isLocalConsoleOtpEnabled(config(devProdTunnelEnv)),false);

  for(const override of [
    {NODE_ENV:'production'},
    {NODE_ENV:'test'},
    {HOST:'0.0.0.0'},
    {DATABASE_URL:'postgresql://fixture:fixture@remote/GymAI'},
    {DATABASE_URL:'postgresql://fixture:fixture@remote:5433/gymaipro'},
    {DATABASE_URL:'postgresql://fixture:fixture@127.0.0.1:5432/gymaipro'},
    {DATABASE_URL:'postgresql://fixture:fixture@127.0.0.1/gymaipro'},
    {DATABASE_URL:'postgresql://fixture:fixture@localhost/Other'},
  ]) {
    assert.equal(localDebugAccountsEnabled(config({...env,...override})),false);
    assert.equal(isLocalConsoleOtpEnabled(config({...env,...override})),false);
  }
  assert.equal(localDebugAccountsEnabled(config({...devProdTunnelEnv,NODE_ENV:'production'})),false);

  // Generic console devCode stays blocked whenever prod markers or non-console transport exist.
  for(const override of [
    {SMS_TRANSPORT:'payamito'},
    {CORS_ORIGINS:'https://gymaipro.ir'},
    {PAYMENTS_ENABLED:'true'},
    {SMS_API_USERNAME:'live_user'},
    {ZIBAL_CALLBACK_URL:'https://gymaipro.ir/api/payments/callback/zibal'},
  ]) {
    assert.equal(isLocalConsoleOtpEnabled(config({...env,...override})),false);
  }

  assert.equal(DEBUG_ACCOUNTS.length,9);
  assert.equal(new Set(DEBUG_ACCOUNTS.map(a=>a.phone)).size,9);
  assert.equal(new Set(DEBUG_ACCOUNTS.map(a=>a.username)).size,9);
  if (fs.existsSync('../lib/debug/debug_test_accounts.dart')) {
    const dart=fs.readFileSync('../lib/debug/debug_test_accounts.dart','utf8');
    const matches=[...dart.matchAll(/phone: '([^']+)',\s*username: '([^']+)',\s*role: '([^']+)'/g)];
    assert.equal(matches.length,9);
    for(const [,phone,username,role] of matches) assert.ok(DEBUG_ACCOUNTS.some(a=>a.phone===phone&&a.username===username&&a.role.toLowerCase()===role));
  }
  assert.equal(isLocalDebugAccount(config(env),{...DEBUG_ACCOUNTS[0],id:'real-user'}),false);
  assert.equal(isLocalDebugAccount(config(devProdTunnelEnv),{...DEBUG_ACCOUNTS[0],isSystem:false}),true);
});

test('debug seed creates nine fixtures, reruns preserve edits, and collisions never promote users',async()=>{
  const users=[];
  const tx={user:{findMany:async()=>users,create:async({data})=>{users.push({...data,profile:{...data.profile.create}});}}};
  const db={$transaction:async work=>work(tx)};
  await assert.rejects(()=>seedDebugAccounts(db,{...env,NODE_ENV:'production'}));
  assert.equal(users.length,0);
  assert.deepEqual(await seedDebugAccounts(db,env),{created:9,existing:0,total:9});
  users[0].profile.displayName='Edited fixture';
  assert.deepEqual(await seedDebugAccounts(db,env),{created:0,existing:9,total:9});
  assert.equal(users[0].profile.displayName,'Edited fixture');
  assert.equal(users.filter(u=>u.role==='ADMIN').length,1);
  assert.ok(users.every(u=>u.wallet.create.balance===0));
  const collision={...DEBUG_ACCOUNTS[0],id:'unrelated-user',profile:{clientDetails:{}}};
  const previous=users.length;
  tx.user.findMany=async()=>[collision];
  await assert.rejects(()=>seedDebugAccounts(db,env),/conflicts/);
  assert.equal(users.length,previous);
});

test('rapid OTP switching bypasses cooldown and real SMS only for exact local fixtures',async()=>{
  let user={...DEBUG_ACCOUNTS[0],isSystem:false}, created=0, smsCalls=0, recent=true;
  const prisma={
    user:{findUnique:async()=>user},
    otpCode:{
      findFirst:async()=>recent?{id:'recent'}:null,
      create:async({data})=>{created++;return {id:'new',...data};},
    },
  };
  const sms={sendOtp:async()=>{smsCalls++;return true;}};
  const service=new AuthService(prisma,new JwtService(),new ConfigService(devProdTunnelEnv),sms);
  assert.equal(service.developmentStatus().debugAccountsEnabled,true);

  // Fixture on dev-prod tunnel: gets devCode, bypasses cooldown, sends ZERO real SMS.
  const sent=await service.sendOtp({phone:user.phone});
  assert.match(sent.devCode,/^[0-9]{6}$/);
  assert.equal(created,1);
  assert.equal(smsCalls,0);

  // Unrelated user with same phone but different id: cooldown still blocks.
  user={...user,id:'another-id'};
  await assert.rejects(()=>service.sendOtp({phone:user.phone}),e=>e.getStatus()===400);
  assert.equal(created,1);

  // Real user without recent OTP on dev-prod tunnel: sends real SMS and NEVER leaks devCode.
  recent=false;
  user={id:'real-user-id',phone:'09120001122',username:'real_user',role:'ATHLETE',isSystem:false};
  const realSent=await service.sendOtp({phone:user.phone});
  assert.equal(realSent.devCode,undefined);
  assert.equal(smsCalls,1);

  const production=new AuthService(prisma,new JwtService(),new ConfigService({...devProdTunnelEnv,NODE_ENV:'production'}),sms);
  assert.equal(production.developmentStatus().debugAccountsEnabled,false);
});
