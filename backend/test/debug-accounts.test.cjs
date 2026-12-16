require('ts-node/register/transpile-only');
require('reflect-metadata');
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {ConfigService}=require('@nestjs/config');
const {JwtService}=require('@nestjs/jwt');
const {DEBUG_ACCOUNTS,localDebugAccountsEnabled,isLocalDebugAccount}=require('../src/modules/auth/debug-accounts');
const {seedDebugAccounts}=require('../scripts/seed-debug-accounts.cjs');
const {AuthService}=require('../src/modules/auth/auth.service');
const env={NODE_ENV:'development',SMS_TRANSPORT:'console',HOST:'127.0.0.1',DATABASE_URL:'postgresql://fixture:fixture@127.0.0.1:5432/GymAI'};

test('debug accounts are local console-only and match all nine Flutter identities',()=>{
  const config=value=>new ConfigService(value);
  assert.equal(localDebugAccountsEnabled(config(env)),true);
  for(const override of [{NODE_ENV:'production'},{NODE_ENV:'test'},{SMS_TRANSPORT:'payamito'},
    {HOST:'0.0.0.0'},{DATABASE_URL:'postgresql://fixture:fixture@remote/GymAI'}, {DATABASE_URL:'postgresql://fixture:fixture@localhost/Other'},
    {CORS_ORIGINS:'https://gymaipro.ir'},{PAYMENTS_ENABLED:'true'},{SMS_API_USERNAME:'live_user'},{ZIBAL_CALLBACK_URL:'https://gymaipro.ir/api/payments/callback/zibal'}]) {
    assert.equal(localDebugAccountsEnabled(config({...env,...override})),false);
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

test('rapid OTP switching bypasses cooldown only for exact local fixtures, verification remains normal',async()=>{
  let user={...DEBUG_ACCOUNTS[0],isSystem:false}, created=0;
  const prisma={user:{findUnique:async()=>user},otpCode:{findFirst:async()=>({id:'recent'}),
    create:async({data})=>{created++;return {id:'new',...data};}}};
  const service=new AuthService(prisma,new JwtService(),new ConfigService(env),{sendOtp:async()=>true});
  assert.equal(service.developmentStatus().debugAccountsEnabled,true);
  const sent=await service.sendOtp({phone:user.phone});
  assert.match(sent.devCode,/^[0-9]{6}$/);
  assert.equal(created,1);
  user={...user,id:'another-id'};
  await assert.rejects(()=>service.sendOtp({phone:user.phone}),e=>e.getStatus()===400);
  assert.equal(created,1);
  const production=new AuthService(prisma,new JwtService(),new ConfigService({...env,NODE_ENV:'production'}),{});
  assert.equal(production.developmentStatus().debugAccountsEnabled,false);
});
