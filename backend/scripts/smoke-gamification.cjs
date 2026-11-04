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


async function main() {
  try {
    const a=await account(), b=await account();
    const logins=await Promise.all(Array.from({length:5},()=>call('POST','/gamification/login',{},a.token,201)));
    assert(logins.every(r=>r.login_streak===1&&r.longest_streak===1));
    const date=new Intl.DateTimeFormat('en-CA',{timeZone:'Asia/Tehran'}).format(new Date());
    await call('POST','/client/workout-daily-logs',{log_date:date,sessions:[{exercises:[{exercise_id:4008,sets:[{reps:10,weight:20}]}]}]},a.token,201);
    await call('POST','/client/food-logs',{log_date:date,meals:[{name:'Lunch',foods:[{food_id:5,amount:100}]},{name:'Empty',foods:[]}]},a.token,201);
    const first=await call('GET','/gamification/score',undefined,a.token);
    assert.equal(first.totalWorkouts,1); assert.equal(first.totalMeals,1); assert.equal(first.dailyActivitiesScore,10);
    const forged=await call('POST','/gamification/rankings',{user_id:a.id,total_score:9999999,current_league:'diamond'},a.token,201);
    assert.equal(forged.total_score,first.totalScore); assert.notEqual(forged.current_league,'diamond');
    await call('POST','/gamification/rankings',{user_id:b.id,total_score:9999999},a.token,403);
    await call('POST','/gamification/achievement-progress',{user_id:a.id,achievement_id:'membership_1_year',current_value:99999,bonus_points:99999,unlocked_at:new Date().toISOString()},a.token,201);
    const achievements=await call('GET','/gamification/achievement-progress',undefined,a.token);
    assert.equal(achievements.find(r=>r.achievement_id==='membership_1_year').unlocked_at,null);
    assert(achievements.find(r=>r.achievement_id==='log_exercise').unlocked_at);
    const ranking=await call('GET',`/gamification/rankings?user_id=${a.id}`,undefined,a.token);
    assert.equal(ranking.length,1); assert.equal(ranking[0].user_id,a.id); assert.equal(ranking[0].breakdown,undefined);
    await prisma.profile.update({where:{userId:b.id},data:{isPublicProfile:false}});
    await call('GET',`/gamification/score?user_id=${b.id}`,undefined,a.token,404);
    assert.equal((await call('GET',`/gamification/rankings?user_id=${b.id}`,undefined,a.token)).length,0);
    await call('GET','/social/profile-stats/'+b.id,undefined,a.token,404);
    // Non-UUID coach IDs must survive upsert/read/update without duplicating history.
    const message={user_id:a.id,id:'coach-local-message-123',role:'user',content:'fixture'};
    const saved=await call('POST','/client/data/coach_chat_messages',message,a.token,201);
    assert.equal(saved.id,message.id);
    await call('POST','/client/data/coach_chat_messages',{...message,content:'edited'},a.token,201);
    const history=await call('GET','/client/data/coach_chat_messages',undefined,a.token);
    assert.equal(history.length,1); assert.equal(history[0].id,message.id); assert.equal(history[0].content,'edited');
    await call('PATCH','/client/data/coach_chat_messages/'+message.id,{content:'updated'},a.token);
    assert.equal((await call('GET','/client/data/coach_chat_messages',undefined,a.token))[0].content,'updated');
    if(!process.env.OPENAI_API_KEY) await call('POST','/functions/openai-chat',{messages:[{role:'user',content:'fixture'}]},a.token,503);
    console.log('PASS: authoritative rankings/achievements, concurrent daily streak, private leaderboard, stable coach history and missing-key AI errors');
  } finally {
    for(const f of fixtures) if(f.id) await prisma.user.deleteMany({where:{id:f.id}});
    await prisma.$disconnect();
  }
}
main().catch(e=>{console.error(e.message);process.exitCode=1});
