import 'dotenv/config';
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from '@prisma/client';
import * as fs from 'fs';
import * as path from 'path';
import { AI_TRAINER_ID } from '../src/modules/client/system.constants';

// Only system identity and published catalog content. Never grant admin roles,
// credit balances, fabricate reviews, reset users, or create paid subscriptions.
export async function seedSystemData(prisma: PrismaClient) {
  const exercises = JSON.parse(fs.readFileSync(path.join(__dirname, 'data/exercises.json'), 'utf8')).items;
  const foods = JSON.parse(fs.readFileSync(path.join(__dirname, 'data/foods.json'), 'utf8')).items;
  if (exercises.length < 100 || foods.length < 100) throw new Error('Incomplete catalog snapshot');
  await prisma.$transaction(async tx => {
    const collisions = await tx.user.findMany({ where: { OR: [
      { id: AI_TRAINER_ID }, { username: 'gymai_trainer' }, { phone: '09000000000' },
    ] } });
    if (collisions.some(u => u.id !== AI_TRAINER_ID || !u.isSystem)) throw new Error('System identity conflicts with an existing account; no users were modified');
    await tx.user.upsert({ where: { id: AI_TRAINER_ID },
      create: { id: AI_TRAINER_ID, phone: '09000000000', username: 'gymai_trainer', role: 'TRAINER', isSystem: true,
        profile: { create: { id: AI_TRAINER_ID, displayName: 'جیم اِی آی', firstName: 'جیم اِی آی', bio: 'مربی هوشمند GymAI', isPublicProfile: true } },
        trainerDetail: { create: { isVerified: true, score: 0 } }, wallet: { create: { balance: 0 } },
      }, update: {},
    });
    for (const exercise of exercises) {
      if (!Number.isInteger(exercise.id) || !exercise.name || !exercise.mainMuscle) throw new Error('Invalid exercise snapshot');
      const existing = await tx.exercise.findUnique({ where: { id: exercise.id } });
      if (existing?.isCustom) throw new Error(`Catalog ID ${exercise.id} conflicts with a custom exercise`);
      await tx.exercise.upsert({ where: { id: exercise.id }, create: exercise, update: exercise });
    }
    for (const food of foods) {
      const existing = await tx.food.findUnique({ where: { id: food.id } });
      if (existing && existing.slug !== food.slug) throw new Error(`Catalog food ID ${food.id} conflicts with existing food`);
      await tx.food.upsert({ where: { id: food.id }, create: food, update: food });
    }
    await tx.$executeRaw`SELECT setval(pg_get_serial_sequence('exercises', 'id'), COALESCE((SELECT MAX(id) FROM exercises), 1), true)`;
    await tx.$executeRaw`SELECT setval(pg_get_serial_sequence('foods', 'id'), COALESCE((SELECT MAX(id) FROM foods), 1), true)`;
  }, { timeout: 120000 });
  return { exercises: exercises.length, foods: foods.length, systemTrainer: AI_TRAINER_ID };
}

if (require.main === module) {
  const prisma = new PrismaClient({ adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }) });
  seedSystemData(prisma).then(result => console.log(JSON.stringify(result)))
    .catch(error => { console.error(error.message); process.exitCode = 1; })
    .finally(() => prisma.$disconnect());
}
