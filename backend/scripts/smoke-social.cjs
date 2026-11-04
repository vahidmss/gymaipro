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
  if(response.status!==expected && route.startsWith('/chat/')) {const e=await response.clone().json(); console.error('Chat failure:',e.error,String(e.message).slice(0,700));}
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
    const a=await account(),b=await account(),c=await account();
    const request=await call('POST',`/social/requests/${b.id}`,{message:'hello'},a.token,201);
    const repeated=await Promise.all([1,2,3].map(()=>call('POST',`/social/requests/${a.id}`,{},b.token,201)));
    assert.ok(repeated.every(r=>r.id===request.id));
    assert.equal((await call('GET','/social/requests?direction=received',undefined,b.token)).length,1);
    await call('POST',`/social/requests/${request.id}/accept`,{},c.token,403);
    await call('POST',`/social/requests/${request.id}/accept`,{},a.token,403);
    await call('POST',`/social/requests/${request.id}/accept`,{},b.token,201);
    assert.equal((await call('GET','/social/friends',undefined,a.token))[0].id,b.id);
    assert.equal((await call('GET','/social/stats',undefined,b.token)).friends_count,1);
    const conv=await call('POST',`/chat/conversations/direct/${b.id}`,{},a.token,201); conversations.push(conv.id);
    const duplicate=await Promise.all([1,2,3].map(()=>call('POST',`/chat/conversations/direct/${a.id}`,{},b.token,201)));
    assert.ok(duplicate.every(r=>r.id===conv.id));
    const peer=await connect(b.token);
    await peer.ack(peer.send('join_room',{conversationId:conv.id}));
    const first=await call('POST',`/chat/conversations/${conv.id}/messages`,{message:'first',sender_id:c.id,client_message_id:'same'},a.token,201);
    assert.equal(first.sender_id,a.id); assert.ok((await peer.event('new_message')).includes(first.id));
    const retry=await call('POST',`/chat/conversations/${conv.id}/messages`,{message:'first',client_message_id:'same'},a.token,201);
    assert.equal(first.id,retry.id);
    await call('PATCH',`/chat/messages/${first.id}`,{message:'forged'},b.token,403);
    await call('PATCH',`/chat/messages/${first.id}`,{message:'edited'},a.token);
    await call('POST',`/social/blocks/${a.id}`,{},b.token,201);
    assert.equal((await call('GET','/social/friends',undefined,a.token)).length,0);
    await call('POST',`/social/requests/${b.id}`,{},a.token,403);
    await call('POST',`/chat/conversations/direct/${b.id}`,{},a.token,403);
    await call('POST',`/chat/conversations/${conv.id}/messages`,{message:'blocked'},a.token,403);
    const blockedPeer=await connect(a.token);
    blockedPeer.send('send_message',{conversationId:conv.id,text:'blocked socket'});
    assert.ok((await blockedPeer.event('exception')).includes('exception'));
    await call('DELETE',`/social/blocks/${b.id}`,undefined,a.token); // cannot remove the other party's block
    assert.equal((await call('GET',`/social/status/${b.id}`,undefined,a.token)).status,'blocked');
    await call('DELETE',`/social/blocks/${a.id}`,undefined,b.token);
    const sent=await Promise.all(Array.from({length:8},(_,i)=>call('POST',`/chat/conversations/${conv.id}/messages`,{message:'parallel '+i,client_message_id:'parallel-'+i},a.token,201)));
    assert.equal(new Set(sent.map(r=>r.id)).size,8);
    assert.equal((await call('GET','/chat/conversations',undefined,b.token))[0].unreadCount,9);
    await call('PATCH',`/chat/conversations/${conv.id}/read`,{},b.token);
    assert.equal((await call('GET','/chat/conversations',undefined,b.token))[0].unreadCount,0);
    await call('POST','/chat/presence',{conversation_id:conv.id,is_active:true},b.token,201);
    assert.equal((await call('GET',`/chat/presence?conversation_id=${conv.id}`,undefined,a.token)).length,1);
    await call('GET',`/chat/presence?conversation_id=${conv.id}`,undefined,c.token,403);
    await prisma.chatParticipantState.update({where:{conversationId_userId:{conversationId:conv.id,userId:b.id}},data:{activeUntil:new Date(Date.now()-1)}});
    assert.equal((await call('GET',`/chat/presence?conversation_id=${conv.id}`,undefined,a.token)).length,0);
    await call('DELETE',`/chat/conversations/${conv.id}`,undefined,b.token);
    assert.equal((await call('GET','/chat/conversations',undefined,b.token)).length,0);
    assert.equal((await call('GET',`/chat/conversations/${conv.id}/messages`,undefined,a.token)).total,9);
    const fresh=await call('POST',`/chat/conversations/${conv.id}/messages`,{message:'after clear'},a.token,201);
    assert.equal((await call('GET','/chat/conversations',undefined,b.token)).length,1);
    const afterClear=await call('GET',`/chat/conversations/${conv.id}/messages`,undefined,b.token);
    assert.equal(afterClear.total,1);assert.equal(afterClear.items[0].id,fresh.id);
    console.log('PASS: friendships, concurrency, blocks, HTTP/WS delivery, unread, presence and per-user clearing');

    await call('DELETE',`/chat/messages/${fresh.id}`,undefined,a.token);
    const tombstone=(await call('GET',`/chat/conversations/${conv.id}/messages?with_tombstones=true`,undefined,b.token)).items.find(r=>r.id===fresh.id);
    assert.equal(tombstone.is_deleted,true); assert(!tombstone.message); assert(!tombstone.attachment_url);
    await call('GET','/chat/public/messages',undefined,a.token);
    await call('POST','/chat/public/read',{},b.token,201);
    const publicId='00000000-0000-4000-8000-000000000002';
    await peer.ack(peer.send('join_room',{conversationId:publicId}));
    const pub=await call('POST','/chat/public/messages',{message:'public test'},a.token,201);
    assert.equal(pub.is_public,true);
    // A previous private-message event can be queued, so match until public arrives.
    let delivered=false;for(let i=0;i<15&&!delivered;i++)delivered=(await peer.event('new_message')).includes(pub.id);
    assert.ok(delivered);
    assert.equal((await call('GET','/chat/public/unread',undefined,b.token)).count,1);
    await call('POST','/chat/public/read',{},b.token,201);
    assert.equal((await call('GET','/chat/public/unread',undefined,b.token)).count,0);
    await call('DELETE',`/chat/messages/${pub.id}`,undefined,b.token,403);
    await call('GET','/chat/public/messages?include_deleted=true',undefined,a.token,403);
    await call('PATCH',`/chat/public/moderation/${a.id}`,{blocked_until:new Date(Date.now()+60000)},b.token,403);
    await prisma.user.update({where:{id:c.id},data:{role:'ADMIN'}}); // disposable fixture only; JWT guard reads current role
    await call('PATCH',`/chat/public/moderation/${a.id}`,{blocked_until:new Date(Date.now()+60000),reason:'test'},c.token);
    await call('POST','/chat/public/messages',{message:'muted'},a.token,403);
    await call('DELETE',`/chat/messages/${pub.id}`,undefined,c.token);
    const deleted=(await call('GET','/chat/public/messages?include_deleted=true',undefined,c.token)).items.find(r=>r.id===pub.id);
    assert.equal(deleted.is_deleted,true);assert.equal(deleted.message,'public test');
    await call('PATCH',`/chat/messages/${pub.id}`,{is_deleted:false},c.token);
    assert.ok((await call('GET','/chat/public/messages',undefined,b.token)).items.some(r=>r.id===pub.id));
    console.log('PASS: public chat, live delivery, per-user read state, moderation, deletion and restore');
  } finally {
    for(const socket of sockets)socket.close();
    if(conversations.length)await prisma.chatConversation.deleteMany({where:{id:{in:conversations}}});
    for(const fixture of fixtures){
      await prisma.user.deleteMany({where:{phone:fixture.phone,username:fixture.username}});
      await prisma.otpCode.deleteMany({where:{phone:fixture.phone,createdAt:{gte:startedAt}}});
    }
    await prisma.$disconnect();
  }
})().catch(e=>{console.error(e.stack);process.exitCode=1;});

