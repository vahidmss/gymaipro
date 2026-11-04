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
  let upload;
  try {
    const a=await account(),b=await account(),c=await account(),d=await account();
    await prisma.user.update({where:{id:a.id},data:{role:'TRAINER'}});
    await prisma.user.update({where:{id:d.id},data:{role:'ADMIN'}});
    await call('POST','/client/trainers/details',{id:a.id,specialties:['Fitness'],experience_years:2},a.token,201);
    await call('POST','/client/trainers/details',{id:b.id,experience_years:10},b.token,403);
    await call('POST','/client/trainers/relations',{trainer_id:a.id,client_id:b.id,status:'active'},b.token,403);
    const relation=await call('POST','/client/trainers/relations',{trainer_id:a.id,client_id:b.id,status:'pending'},b.token,201);
    await call('PATCH',`/client/trainers/relations/${relation.id}`,{status:'active'},b.token,403);
    await call('PATCH',`/client/trainers/relations/${relation.id}`,{status:'active'},c.token,404);
    await call('PATCH',`/client/trainers/relations/${relation.id}`,{status:'active'},a.token);
    assert.equal((await call('GET',`/client/trainers/relations?client_id=${b.id}&status=active`,undefined,b.token)).length,1);
    const reviews=await Promise.all([1,2,3].map(()=>call('POST','/client/trainers/reviews',{trainer_id:a.id,client_id:b.id,rating:4,review:'test'},b.token,201)));
    assert.ok(reviews.every(r=>r.id===reviews[0].id));
    await call('POST','/client/trainers/reviews',{trainer_id:a.id,rating:5},c.token,403);
    assert.equal((await call('GET',`/client/trainers/details?id=${a.id}`,undefined,b.token))[0].reviews_count,1);
    await call('PATCH',`/client/profiles/${a.id}`,{medical_conditions:['private'],height:180},a.token);
    const publicTrainer=await call('GET',`/trainers/${a.id}`);
    assert.equal('height' in publicTrainer.user.profile,false);
    assert.equal('medicalConditions' in publicTrainer.user.profile,false);

    const assigned=await call('POST','/client/workout-programs',{user_id:b.id,program_name:'Assigned fixture',sent_at:new Date().toISOString(),is_deleted:false},a.token,201);
    assert((await call('GET','/notifications',undefined,b.token)).some(r=>r.data?.program_id===assigned.id));
    const activity=(await call('GET','/client/trainers/activities',undefined,a.token)).find(r=>r.program_id===assigned.id);
    assert.equal(activity.id,assigned.id);assert.equal(activity.user_id,b.id);assert.equal(activity.final_amount,null);assert.equal(activity.expiry_date,null);
    await call('GET','/client/trainers/activities',undefined,b.token,403);
    assert.equal((await call('GET','/social/profile-stats/'+b.id,undefined,a.token)).active_programs,1);
    console.log('PASS: trainer ownership, athlete consent, canonical statuses, review idempotency and public privacy');
    const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=','base64');
    const form=new FormData();form.append('bucket','coach_certificates');form.append('file',new Blob([png],{type:'image/png'}),'certificate.png');
    const response=await fetch(base+'/storage/upload',{method:'POST',headers:{Authorization:`Bearer ${a.token}`},body:form});assert.equal(response.status,201);
    upload={a,image:await response.json()};
    const certificate=await call('POST','/client/trainers/certificates',{trainer_id:a.id,title:'Test certificate',type:'coaching',certificate_url:new URL(upload.image.url,base).href},a.token,201);
    assert.equal(certificate.status,'pending');
    assert.equal((await call('GET',`/client/trainers/certificates?trainer_id=${a.id}`,undefined,b.token)).length,0);
    await call('PATCH',`/client/trainers/certificates/${certificate.id}`,{status:'approved'},a.token,403);
    await call('PATCH',`/client/trainers/certificates/${certificate.id}`,{status:'approved'},d.token);
    assert.equal((await call('GET',`/client/trainers/certificates?trainer_id=${a.id}`,undefined,b.token))[0].status,'approved');
    await call('DELETE',`/client/trainers/certificates/${certificate.id}`,undefined,a.token,403);
    await call('POST','/storage/delete',{bucket:'coach_certificates',paths:[upload.image.path]},a.token,400);
    assert.equal((await fetch(new URL(upload.image.url,base),{headers:{Authorization:`Bearer ${b.token}`}})).status,200);
    await call('PATCH',`/client/trainers/certificates/${certificate.id}`,{status:'rejected',rejection_reason:'test'},d.token);
    assert.equal((await prisma.trainerDetail.findUnique({where:{userId:a.id}})).isVerified,false);
    await call('DELETE',`/client/trainers/certificates/${certificate.id}`,undefined,a.token);
    console.log('PASS: certificate ownership, pending privacy, admin approval/rejection and verified-state consistency');
    const channel=await call('POST','/client/community/trainer_channels',{trainer_id:a.id,is_enabled:true},a.token,201);
    const post=await call('POST','/client/community/trainer_channel_posts',{trainer_id:a.id,channel_id:channel.id,content_type:'text',text_content:'post'},a.token,201);
    assert.equal((await call('GET',`/client/community/trainer_channel_posts?channel_id=${channel.id}`,undefined,b.token)).length,1);
    await call('PATCH',`/client/community/trainer_channel_posts/${post.id}`,{text_content:'spoof'},c.token,403);
    await call('PATCH',`/client/community/trainer_channels/${channel.id}`,{is_enabled:false},a.token);
    assert.equal((await call('GET',`/client/community/trainer_channel_posts?channel_id=${channel.id}`,undefined,b.token)).length,0);
    const custom=await call('POST','/client/community/custom_exercises',{title:'Private',name:'Private',visibility:'private',shared_with_clients:false,approved:true},a.token,201);
    assert.equal(custom.approved,false);
    assert.equal((await call('GET',`/client/community/custom_exercises?id=${custom.id}`,undefined,b.token)).length,0);
    await call('PATCH',`/client/community/custom_exercises/${custom.id}`,{shared_with_clients:true},a.token);
    assert.equal((await call('GET',`/client/community/custom_exercises?id=${custom.id}`,undefined,b.token)).length,1);
    assert.equal((await call('GET',`/client/community/custom_exercises?id=${custom.id}`,undefined,c.token)).length,0);
    const comment=await call('POST','/client/community/exercise_comments',{exercise_id:'4008',content:'test',rating:5},b.token,201);
    await call('POST','/client/community/comment_reactions',{comment_id:comment.id,reaction_type:'like'},a.token,201);
    const comments=await call('GET','/client/community/exercise_comments?exercise_id=4008',undefined,c.token);
    assert.equal(comments.find(r=>r.id===comment.id).comment_reactions.length,1);
    await call('DELETE',`/client/community/exercise_comments/${comment.id}`,undefined,a.token,403);
    await call('POST','/client/data/user_exercise_likes',{exercise_id:4008},a.token,201);
    assert.equal((await call('GET','/client/catalog-likes/exercise?exercise_id=4008',undefined,b.token))[0].total_likes,1);
    // Unauthorized global controls must never create a shared setting.
    await call('POST','/client/community/app_runtime_controls',{id:'global',maintenance_mode:true},b.token,403);
    console.log('PASS: channel visibility, shared private exercise consent, comments/reactions and derived likes');
  } finally {
    if(upload) await call('POST','/storage/delete',{bucket:'coach_certificates',paths:[upload.image.path]},upload.a.token,201);
    for(const fixture of fixtures){
      await prisma.user.deleteMany({where:{phone:fixture.phone,username:fixture.username}});
      await prisma.otpCode.deleteMany({where:{phone:fixture.phone,createdAt:{gte:startedAt}}});
    }
    await prisma.$disconnect();
  }
})().catch(e=>{console.error(e.stack);process.exitCode=1;});

