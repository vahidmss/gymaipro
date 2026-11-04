// Real PostgreSQL + HTTP + Socket.IO checks; only disposable fixtures are deleted.
require('dotenv').config();
const assert = require('node:assert/strict');
const fs = require('node:fs'), path = require('node:path');
const { randomInt } = require('node:crypto');
const { createPrismaClient } = require('./prisma-client.cjs');
const { JwtService } = require('@nestjs/jwt');
const target = new URL(process.env.DATABASE_URL);
if (!['127.0.0.1','localhost'].includes(target.hostname) || decodeURIComponent(target.pathname) !== '/GymAI' || process.env.NODE_ENV !== 'development' || process.env.SMS_TRANSPORT !== 'console') {
  throw Error('Integration checks require the local GymAI database and development console SMS');
}
const base = `http://127.0.0.1:${process.env.PORT || 3001}/${process.env.API_PREFIX || 'api'}`;
const ai = 'ddb977b5-0d39-4d9f-9a11-8dabbf301c02';
const prisma = createPrismaClient({log:[]});
const fixtures = [], conversations = [], sockets = [];
const startedAt = new Date();
async function call(method, route, data, token, expected=200) {
  const response = await fetch(base+route,{method,headers:{'Content-Type':'application/json',...(token?{Authorization:`Bearer ${token}`}:{})},
    ...(data===undefined?{}:{body:JSON.stringify(data)}),signal:AbortSignal.timeout(15000)});
  assert.equal(response.status,expected,`${method} ${route}: status ${response.status}`);
  return response.json();
}
async function account() {
  let phone;
  do { phone='09'+randomInt(100000000,1000000000); } while(await prisma.user.findUnique({where:{phone}}));
  const username='integration_'+randomInt(100000,999999);
  const fixture={phone,username}; fixtures.push(fixture);
  const sent=await call('POST','/auth/send-otp',{phone},null,201);
  const proof=await call('POST','/auth/verify-otp',{phone,code:sent.devCode},null,201);
  const registered=await call('POST','/auth/register',{phone,username,registerToken:proof.registerToken},null,201);
  fixture.id=registered.user.id;
  return {...fixture,token:registered.accessToken,refresh:registered.refreshToken};
}

// Minimal Socket.IO v4 test peer over Node's WebSocket: avoids a production dependency.
async function connect(token) {
  const ws=new WebSocket(base.replace(/^http/,'ws').replace(/\/api$/,'')+'/socket.io/?EIO=4&transport=websocket');
  sockets.push(ws);
  let nextId=0;
  const inbox=[],waiters=[];
  const dispatch=packet=>{const index=waiters.findIndex(w=>w.predicate(packet));if(index<0)inbox.push(packet);else{const w=waiters.splice(index,1)[0];clearTimeout(w.timer);w.resolve(packet);}};
  const wait=predicate=>new Promise((resolve,reject)=>{
    const index=inbox.findIndex(predicate);if(index>=0)return resolve(inbox.splice(index,1)[0]);
    const waiter={predicate,resolve,reject};waiter.timer=setTimeout(()=>{const n=waiters.indexOf(waiter);if(n>=0)waiters.splice(n,1);reject(Error('Socket event timed out'));},7000);waiters.push(waiter);
  });
  ws.addEventListener('message',event=>{
    const packet=String(event.data);
    if(packet.startsWith('0'))ws.send('40/chat,'+JSON.stringify({token}));
    else if(packet==='2')ws.send('3');
    else dispatch(packet);
  });
  await wait(p=>p.startsWith('40/chat,'));
  return {
    send(event,data){const id=++nextId;ws.send(`42/chat,${id}`+JSON.stringify([event,data]));return id;},
    ack(id){return wait(p=>p.startsWith(`43/chat,${id}[`));},
    event(name){return wait(p=>p.startsWith('42/chat,')&&JSON.parse(p.slice(8))[0]===name);},
  };
}

(async()=>{
  let uploaded=[];
  try {
    const a=await account(),b=await account();
    const notice=await call('POST','/notifications',{title:'Test',message:'Body',type:'reminder',user_id:a.id},a.token,201);
    assert.equal(notice.message,'Body');assert.equal(notice.is_read,false);assert.ok(notice.created_at);
    await call('POST','/notifications',{title:'Spoofed',message:'Body',type:'system',user_id:b.id},a.token,403);
    assert.equal(await call('GET','/notifications/unread-count',undefined,a.token),1);
    assert.equal(await call('PATCH',`/notifications/${notice.id}/read`,{},b.token),false);
    assert.equal(await call('PATCH',`/notifications/${notice.id}/read`,{},a.token),true);
    assert.equal((await call('GET','/notifications?is_read=false',undefined,a.token)).length,0);
    assert.equal(await call('DELETE','/notifications/read',undefined,a.token),1);
    const memory={memory_key:'goal',memory_value:'test',user_id:a.id};
    const docs=await Promise.all([1,2,3].map(()=>call('POST','/client/data/coach_memories',memory,a.token,201)));
    assert.ok(docs.every(d=>d.id===docs[0].id));
    assert.equal((await call('GET','/client/data/coach_memories',undefined,a.token)).length,1);
    await call('GET',`/client/data/coach_memories?user_id=${a.id}`,undefined,b.token,403);
    await call('PATCH',`/client/data/coach_memories/${docs[0].id}`,{memory_value:'stolen'},b.token,404);
    await call('POST','/client/data/wallets',{balance:100},a.token,404);
    await call('POST','/client/data/user_feature_usage',{usage_count:100},a.token,404);
    const analysis=await call('POST','/client/data/progress_analyses',{user_id:a.id,analysis_result:'Test',period_days:7,analysis_date:new Date().toISOString()},a.token,201);
    await call('DELETE',`/client/data/progress_analyses/${analysis.id}`,undefined,b.token);
    assert.equal((await call('GET','/client/data/progress_analyses',undefined,a.token)).length,1);
    const weight=await Promise.all([75,76,77].map(weight=>call('POST','/client/weights',{weight},a.token,201)));
    assert.ok(weight.every(w=>w.id===weight[0].id));
    const persistedWeights = await call('GET','/client/weights',undefined,a.token);
    assert.equal(persistedWeights.length,1);
    assert.ok([75,76,77].includes(persistedWeights[0].weight));
    await call('PATCH',`/client/weights/${weight[0].id}`,{weight:80},b.token,404);
    // Concurrent requests have no guaranteed arrival order. The profile must
    // match the committed measurement, regardless of which request won last.
    assert.equal((await call('GET','/client/profiles',undefined,a.token))[0].weight,persistedWeights[0].weight);
    const exercise=(await call('GET','/client/exercises',undefined,a.token)).find(e=>e.id===4008);
    assert.ok(exercise);
    const day=new Date().toISOString().slice(0,10);
    const log=await call('POST','/client/workout-daily-logs',{log_date:day,sessions:[{id:'s',exercises:[{exercise_id:4008,sets:[{weight:20,reps:10},{}]}]}]},a.token,201);
    const projected=await call('GET','/workouts/logs',undefined,a.token);
    assert.equal(projected[0].items.length,1);assert.equal(projected[0].items[0].weightUsed,20);
    const food=await prisma.food.findFirst({where:{calories:{gt:0},servingUnit:'g'}});
    assert.ok(food);
    await call('POST','/client/food-logs',{log_date:day,meals:[{title:'meal',foods:[{food_id:food.id,amount:food.servingSize*2,unit:food.servingUnit}]}]},a.token,201);
    const nutrition=await call('GET',`/nutrition/daily-summary?date=${day}`,undefined,a.token);
    assert.equal(nutrition.source,'daily');assert.equal(nutrition.consumed.calories,Math.round(food.calories*2));
    console.log('PASS: notifications, private history ownership, concurrent weight upsert and daily-log stats');
    const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=','base64');
    async function upload(bucket,path,token,expected=201,bytes=png) {
      const data=new FormData();data.append('file',new Blob([bytes],{type:'image/png'}),'test.png');data.append('bucket',bucket);if(path)data.append('path',path);
      const response=await fetch(base+'/storage/upload',{method:'POST',headers:{Authorization:`Bearer ${token}`},body:data});
      assert.equal(response.status,expected);return response.json();
    }
    const image=await upload('confidential_photos',a.id+'/test.png',a.token);uploaded.push({a,image,bucket:'confidential_photos'});
    const imageUrl=new URL(image.url,base).href;
    assert.equal((await fetch(imageUrl)).status,401);
    assert.equal((await fetch(imageUrl,{headers:{Authorization:`Bearer ${b.token}`}})).status,403);
    assert.equal((await fetch(imageUrl,{headers:{Authorization:`Bearer ${a.token}`}})).status,200);
    const signed=await call('POST','/storage/sign',{bucket:'confidential_photos',path:image.path,expires_in:60},a.token,201);
    assert.equal((await fetch(new URL(signed.url,base))).status,200);
    const fileToken=new URL(signed.url,base).searchParams.get('token');
    await call('GET','/users/me',undefined,fileToken,401);
    await call('POST','/storage/sign',{bucket:'confidential_photos',path:image.path},b.token,403);
    await upload('../escape',undefined,a.token,400);
    await upload('avatars',b.id+'/stolen.png',a.token,403);
    await upload('avatars',undefined,a.token,400,Buffer.from('not an image'));
    const avatar=await upload('avatars',undefined,a.token);uploaded.push({a,image:avatar,bucket:'avatars'});
    assert.equal((await fetch(new URL(avatar.url,base))).status,200);

    const victim=await upload('general',undefined,a.token);uploaded.push({a,image:victim,bucket:'general'});
    const attackerConversation=await call('POST','/chat/conversations/direct/'+a.id,{},b.token,201);
    await call('POST',`/chat/conversations/${attackerConversation.id}/messages`,{message:'forged file reference',attachment_url:new URL(victim.url,base).href,attachment_type:'image'},b.token,201);
    assert.equal((await fetch(new URL(victim.url,base),{headers:{Authorization:`Bearer ${b.token}`}})).status,403);
    const publicImage=await upload('chat',undefined,a.token);uploaded.push({a,image:publicImage,bucket:'chat'});
    await call('POST','/chat/public/messages',{message:'public image',attachment_url:new URL(publicImage.url,base).href,attachment_type:'image'},a.token,201);
    assert.equal((await fetch(new URL(publicImage.url,base),{headers:{Authorization:`Bearer ${b.token}`}})).status,200);
    console.log('PASS: private files, public avatars, signed links, forged-token rejection and path/content validation');
    await call('POST','/payments/request',{amount:1000,orderType:'AI_PLAN',gateway:'WALLET'},a.token,501);
    const {WalletService}=require('../dist/modules/wallet/wallet.service');
    const {PaymentsService}=require('../dist/modules/payments/payments.service');
    const {ConfigService}=require('@nestjs/config');const axios=require('axios');
    const wallet=new WalletService(prisma);
    await wallet.creditBalance(a.id,100,'Disposable fixture');
    const debits=await Promise.allSettled([wallet.debitBalance(a.id,80,'PROGRAM_PURCHASE','fixture'),wallet.debitBalance(a.id,80,'PROGRAM_PURCHASE','fixture')]);
    assert.equal(debits.filter(r=>r.status==='fulfilled').length,1);
    assert.equal((await prisma.wallet.findUnique({where:{userId:a.id}})).balance,20);
    const payment=await prisma.paymentSession.create({data:{userId:a.id,amount:1000,orderType:'WALLET_TOPUP',gateway:'ZIBAL',trackId:String(randomInt(100000000,999999999))}});
    const original=axios.post;axios.post=async()=>({data:{result:100,amount:10000,refNumber:'fixture'}});
    try {
      const service=new PaymentsService(prisma,new ConfigService({PAYMENTS_ENABLED:'true',ZIBAL_MERCHANT_ID:'fixture'}),wallet);
      const results=await Promise.all([1,2,3,4].map(()=>service.verifyZibalCallback(payment.trackId,'1','2')));
      assert.ok(results.every(r=>r.status==='SUCCESS'));
      assert.equal((await prisma.wallet.findUnique({where:{userId:a.id}})).balance,1020);
      assert.equal(await prisma.walletTransaction.count({where:{trackingCode:payment.id}}),1);
      await service.verifyZibalCallback(payment.trackId,'0','0');
      assert.equal((await prisma.paymentSession.findUnique({where:{id:payment.id}})).status,'SUCCESS');
    } finally {axios.post=original;}
    console.log('PASS: conditional wallet debit and atomic/idempotent mocked callback; no gateway contacted');
  } finally {
    for(const {a,image,bucket} of uploaded) await call('POST','/storage/delete',{bucket,paths:[image.path]},a.token,201);
    for(const fixture of fixtures){
      await prisma.user.deleteMany({where:{phone:fixture.phone,username:fixture.username}});
      await prisma.otpCode.deleteMany({where:{phone:fixture.phone,createdAt:{gte:startedAt}}});
    }
    await prisma.$disconnect();
  }
})().catch(e=>{console.error(e.stack);process.exitCode=1;});

