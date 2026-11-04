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
  try {
    assert.equal((await call('GET','/health')).database,'ok');
    const fixturePath=path.resolve(__dirname,'../../.local/integration-audit/starter-fixture.json');
    assert.ok(fs.existsSync(fixturePath),'Generate the real Dart starter fixture first (see LOCAL_SERVER.md)');
    const starter=JSON.parse(fs.readFileSync(fixturePath,'utf8'));
    const a=await account(),b=await account(),c=await account();
    await call('PATCH',`/client/profiles/${a.id}`,{medical_conditions:['private'],height:180,active_program_id:null},a.token);
    const privateProfile=await prisma.profile.findUnique({where:{userId:a.id}});
    const publicRow=(await call('GET',`/client/profiles?id=${privateProfile.id}`,undefined,b.token))[0];
    assert.equal(publicRow.id,a.id);assert.equal(publicRow.auth_user_id,a.id);
    for(const key of ['phone_number','birth_date','height','weight','medical_conditions','active_program_id','nutrition_goal_mode'])assert.equal(key in publicRow,false,key+' leaked');
    assert.deepEqual((await call('GET',`/client/profiles?id=${a.id}`,undefined,a.token))[0].medical_conditions,['private']);
    assert.equal((await call('GET','/client/profiles?role=trainer&username=gymai_trainer',undefined,a.token))[0].id,ai);
    await prisma.profile.update({where:{userId:a.id},data:{isPublicProfile:false}});
    assert.deepEqual(await call('GET',`/client/profiles?id=${a.id}`,undefined,b.token),[]);
    await prisma.profile.update({where:{userId:a.id},data:{isPublicProfile:true}});
    await call('POST','/auth/send-otp',{phone:'09000000000'},null,400);
    const systemToken=new JwtService({secret:process.env.JWT_SECRET}).sign({sub:ai,phone:'09000000000',role:'TRAINER'});
    await call('GET','/users/me',undefined,systemToken,401);
    console.log('PASS: canonical/legacy profile lookup, public privacy and system-account login protection');
    const exercises=await call('GET','/client/exercises',undefined,a.token);
    const foods=await call('GET','/client/foods',undefined,a.token);
    assert.equal(exercises.length,318);assert.equal(foods.length,151);
    assert.ok(exercises.find(x=>x.id===4008)?.exercise_extended_json?.classification);
    assert.ok(foods.filter(x=>Number(x.meta.calories)>0).length>140);
    console.log('PASS: complete local exercise and food catalogs with original IDs');
    const installed=await Promise.all([1,2,3].map(()=>call('POST','/client/starter-program',starter,a.token,201)));
    const id=installed[0].program.id;
    assert.ok(installed.every(x=>x.program.id===id));
    assert.equal(installed.filter(x=>x.is_new_student).length,1);
    assert.equal(installed[0].program.trainer_id,ai);
    assert.equal(await prisma.workoutProgram.count({where:{athleteId:a.id,sourceKey:'gymai_starter'}}),1);
    assert.equal(await prisma.trainerClientRelation.count({where:{athleteId:a.id,trainerId:ai,status:'ACCEPTED'}}),1);
    const refreshed=await call('POST','/auth/refresh',{refreshToken:a.refresh},null,201);
    assert.equal((await call('GET',`/client/profiles?id=${a.id}`,undefined,refreshed.accessToken))[0].active_program_id,id);
    await call('PATCH',`/client/profiles/${a.id}`,{active_session_date:'2026-11-04'},a.token);
    assert.equal((await call('GET','/client/profiles',undefined,a.token))[0].active_session_date,'2026-11-04');
    await call('PATCH',`/client/profiles/${b.id}`,{active_program_id:id},b.token,403);
    await call('POST','/client/starter-program/activate',{program_id:id},b.token,404);
    const draft=await call('POST','/client/workout-programs',{program_name:'Draft',data:{sessions:[]}},a.token,201);
    const published=await call('GET','/client/workout-programs?is_deleted=false&sent_at_not_is=null',undefined,a.token);
    assert.ok(published.some(p=>p.id===id));assert.ok(!published.some(p=>p.id===draft.id));
    await call('POST','/workouts/programs',{title:'Unauthorized',athleteId:b.id,days:[]},a.token,403);
    await call('POST','/workouts/programs',{title:'Invalid catalog reference',days:[{dayNumber:1,title:'Day',exercises:[{exerciseId:-1,sets:3,reps:'12'}]}]},a.token,400);
    assert.equal((await prisma.workoutProgram.findUnique({where:{id}})).isActive,true);
    await call('POST','/client/workout-programs',{program_name:'Spoofed',trainer_id:ai},a.token,403);
    await call('PATCH',`/client/workout-programs/${id}`,{is_deleted:true},a.token);
    assert.equal((await call('GET','/client/profiles',undefined,a.token))[0].active_program_id,null);
    const restored=await call('POST','/client/starter-program',starter,a.token,201);
    assert.equal(restored.program.id,id);assert.equal(restored.program.is_deleted,false);
    await call('DELETE',`/client/workout-programs/${id}`,undefined,a.token);
    const cleared=(await call('GET','/client/profiles',undefined,a.token))[0];
    assert.equal(cleared.active_program_id,null);assert.equal(cleared.active_session_date,null);
    console.log('PASS: real Dart starter, simultaneous install idempotency, active selection persistence and ownership');
    const conversation=await call('POST',`/chat/conversations/direct/${b.id}`,{},a.token,201);conversations.push(conversation.id);
    await call('GET',`/chat/conversations/${conversation.id}/messages`,undefined,c.token,403);
    await call('PATCH',`/chat/conversations/${conversation.id}/read`,{},c.token,403);
    const attacker=await connect(c.token);
    for(const event of ['join_room','typing','send_message']) {
      attacker.send(event,{conversationId:conversation.id,text:'forbidden'});
      const exception = await attacker.event('exception');
      assert.ok(exception.includes('Conversation access denied'), exception);
    }
    attacker.send('join_channel',{channel:`user_${a.id}`});
    assert.ok((await attacker.event('exception')).includes('Channel access denied'));
    const peerA=await connect(a.token),peerB=await connect(b.token);
    await peerA.ack(peerA.send('join_room',{conversationId:conversation.id}));
    await peerB.ack(peerB.send('join_room',{conversationId:conversation.id}));
    await peerA.ack(peerA.send('send_message',{conversationId:conversation.id,text:'integration message'}));
    assert.ok((await peerB.event('new_message')).includes('integration message'));
    const messages=await call('GET',`/chat/conversations/${conversation.id}/messages`,undefined,b.token);
    assert.equal(messages.total,1);assert.equal(messages.items[0].senderId,a.id);
    await call('PATCH',`/chat/conversations/${conversation.id}/read`,{},b.token);
    console.log('PASS: private HTTP/Socket.IO membership, blocked joins/sends/typing, authorized delivery');
  } finally {
    for(const socket of sockets)socket.close();
    if(conversations.length)await prisma.chatConversation.deleteMany({where:{id:{in:conversations}}});
    for(const fixture of fixtures){
      await prisma.user.deleteMany({where:{phone:fixture.phone,username:fixture.username}});
      await prisma.otpCode.deleteMany({where:{phone:fixture.phone,createdAt:{gte:startedAt}}});
    }
    const activeClientsCount=await prisma.trainerClientRelation.count({where:{trainerId:ai,status:'ACCEPTED'}});
    await prisma.trainerDetail.update({where:{userId:ai},data:{activeClientsCount}});
    await prisma.$disconnect();
  }
})().catch(e=>{console.error(e.message);process.exitCode=1;});
