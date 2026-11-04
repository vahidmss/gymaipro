require('ts-node/register/transpile-only');
require('reflect-metadata');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { ChatService } = require('../src/modules/chat/chat.service');
const { ChatGateway } = require('../src/modules/chat/chat.gateway');

test('private messages and read receipts require membership before touching message rows', async () => {
  const prisma = { chatConversation: { findUnique: async () => ({ type:'DIRECT',participant1Id:'a',participant2Id:'b' }) },
    chatMessage: { findMany: () => assert.fail('unauthorized read'), count: () => assert.fail('unauthorized count'), updateMany: () => assert.fail('unauthorized receipt') } };
  const service = new ChatService(prisma);
  await service.assertCanAccessConversation('a','room');
  await assert.rejects(service.getMessages('room','c'), e=>e.getStatus()===403);
  await assert.rejects(service.markAsRead('room','c'), e=>e.getStatus()===403);
});

test('socket join, typing, send and notification channels reject non-members', async () => {
  const prisma = { user: {findUnique:async()=>({isActive:true})} };
  const service = { assertCanAccessConversation:async()=>{throw Error('denied');} };
  const gateway = new ChatGateway({},prisma,service);
  const client = {data:{userId:'intruder'},join:()=>assert.fail('joined'),to:()=>assert.fail('emitted')};
  for(const action of ['handleJoinRoom','handleTyping','handleSendMessage']) {
    await assert.rejects(gateway[action](client,{conversationId:'private',text:'x'}),e=>e.getError()==='Conversation access denied');
  }
  await assert.rejects(gateway.handleJoinChannel(client,{channel:'user_victim'}),e=>e.getError()==='Channel access denied');
});

test('socket accepts active access-token accounts and keeps presence across multiple sockets', async()=>{
  const prisma={user:{findUnique:async()=>({isActive:true,isSystem:false})}};
  const gateway=new ChatGateway({verify:()=>({sub:'a',phone:'x',role:'ATHLETE'})},prisma,{});
  const events=[];
  gateway.server={emit:(event,data)=>events.push(data)};
  const client=id=>({id,handshake:{auth:{token:'valid'}},data:{},join:()=>{},disconnect:()=>assert.fail('disconnected')});
  const a=client('first'),b=client('second');
  await gateway.handleConnection(a);await gateway.handleConnection(b);
  gateway.handleDisconnect(a);
  assert.equal(events.at(-1).isOnline,true);
  gateway.handleDisconnect(b);
  assert.equal(events.at(-1).isOnline,false);
});
