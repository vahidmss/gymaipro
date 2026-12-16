require('ts-node/register/transpile-only');
require('dotenv').config({quiet:true});
const {DEBUG_ACCOUNTS, localDebugAccountsEnabled} = require('../src/modules/auth/debug-accounts');
const {createPrismaClient} = require('./prisma-client.cjs');

async function seedDebugAccounts(prisma, env = process.env) {
  if (!localDebugAccountsEnabled({get:(key,fallback)=>env[key] ?? fallback})) {
    throw Error('Debug seed requires development, console SMS, loopback HOST and local GymAI database');
  }
  return prisma.$transaction(async tx => {
    // Check every collision before writing. Never promote an unrelated user.
    const existing = await tx.user.findMany({where:{OR:DEBUG_ACCOUNTS.flatMap(a=>[{id:a.id},{phone:a.phone},{username:a.username}])},include:{profile:true}});
    for (const user of existing) {
      const account=DEBUG_ACCOUNTS.find(a=>a.id===user.id && a.phone===user.phone && a.username===user.username && a.role===user.role);
      if(!account || user.isSystem || user.profile?.clientDetails?.debug_test_account!==true) {
        throw Error('Debug identity conflicts with an existing account; no accounts were changed');
      }
    }
    let created=0;
    for (const account of DEBUG_ACCOUNTS) {
      if(existing.some(user=>user.id===account.id)) continue;
      await tx.user.create({data:{id:account.id,phone:account.phone,username:account.username,role:account.role,
        profile:{create:{id:account.id,displayName:account.label,firstName:account.label,
          bio:'حساب آزمایشی محلی GymAI',isPublicProfile:true,gender:'MALE',birthDate:new Date('2000-01-01T00:00:00Z'),
          height:175,weight:75,activityLevel:'moderately_active',fitnessGoal:'general_fitness',
          clientDetails:{debug_test_account:true,experience_level:'beginner',fitness_goals:['تناسب اندام']}}},
        wallet:{create:{balance:0}},
        ...(account.role==='TRAINER'?{trainerDetail:{create:{bio:'مربی آزمایشی محلی',isVerified:true,score:0,
          workoutProgramFee:150000,mealPlanFee:120000}}}:{}),
      }});
      created++;
    }
    return {created,existing:DEBUG_ACCOUNTS.length-created,total:DEBUG_ACCOUNTS.length};
  });
}
module.exports={seedDebugAccounts};
if(require.main===module) {
  const prisma=createPrismaClient();
  seedDebugAccounts(prisma).then(result=>console.log(JSON.stringify(result)))
    .catch(error=>{console.error(error.message);process.exitCode=1;})
    .finally(()=>prisma.$disconnect());
}
