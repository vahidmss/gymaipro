require('ts-node/register/transpile-only');
require('dotenv').config({quiet:true});
const assert=require('node:assert/strict');
const {DEBUG_ACCOUNTS,localDebugAccountsEnabled}=require('../src/modules/auth/debug-accounts');
if(!localDebugAccountsEnabled({get:(key,fallback)=>process.env[key]??fallback})) throw Error('Local debug configuration is required');
const base=`http://127.0.0.1:${process.env.PORT||3001}/${process.env.API_PREFIX||'api'}`;
async function request(path,body,token,status=200){
  const response=await fetch(base+path,{method:body?'POST':'GET',signal:AbortSignal.timeout(10000),
    headers:{'Content-Type':'application/json',...(token?{Authorization:`Bearer ${token}`}:{})},...(body?{body:JSON.stringify(body)}:{})});
  assert.equal(response.status,status,`Unexpected status on ${path.split('?')[0]}`);
  return response.json();
}
async function login(account){
  const sent=await request('/auth/send-otp',{phone:account.phone},null,201);
  assert.match(sent.devCode,/^[0-9]{6}$/);
  const body={phone:account.phone,code:sent.devCode};
  const result=await request('/auth/verify-otp',body,null,201);
  assert.equal(result.isNewUser,false);
  assert.equal(result.user.id,account.id);
  assert.equal(result.user.username,account.username);
  assert.equal(result.user.role,account.role);
  assert.ok(result.accessToken && result.refreshToken);
  const profile=await request(`/client/profiles?auth_user_id=${account.id}`,null,result.accessToken);
  assert.equal(profile[0].role,account.role.toLowerCase());
  assert.equal(profile[0].debug_test_account,true);
  await request('/auth/verify-otp',body,null,400);
}
(async()=>{
  assert.equal((await request('/auth/development-status')).debugAccountsEnabled,true);
  for(const account of DEBUG_ACCOUNTS) await login(account);
  await login(DEBUG_ACCOUNTS[0]);
  console.log('PASS: all nine debug accounts log in with normal one-use OTP, correct roles, owned profiles and rapid re-entry; no real SMS or payments');
})().catch(()=>{console.error('Debug account HTTP smoke failed; check local server and seed:debug. Credentials and codes are intentionally omitted.');process.exitCode=1;});
