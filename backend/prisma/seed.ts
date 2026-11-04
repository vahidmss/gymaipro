import 'dotenv/config';
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient, Role } from '@prisma/client';
import * as fs from 'fs';
import * as path from 'path';

const prisma = new PrismaClient({ adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }) });

async function main() {
  console.log('--- Starting GymAI Pro Database Seed ---');

  // 1. Create Default AI Trainer
  const aiTrainerId = 'ddb977b5-0d39-4d9f-9a11-8dabbf301c02';
  await prisma.user.upsert({
    where: { id: aiTrainerId },
    create: {
      id: aiTrainerId,
      phone: '09000000000',
      username: 'gymai_coach',
      role: Role.TRAINER,
      profile: {
        create: {
          displayName: 'جیم اِی آی (مربی هوشمند)',
          bio: 'مربی رسمی هوش مصنوعی GymAI Pro، متخصص در طراحی برنامه‌های علمی تناسب اندام، افزایش حجم و چربی‌سوزی.',
          avatarUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=gymai',
          points: 9999,
          league: 'الماس',
        },
      },
      trainerDetail: {
        create: {
          bio: 'مربی رسمی هوش مصنوعی GymAI Pro',
          experienceYears: 10,
          specializations: 'طراحی برنامه تمرینی هوشمند, رژیم غذایی, آنالیز پیشرفت',
          monthlyFee: 0,
          workoutProgramFee: 150000,
          mealPlanFee: 120000,
          isVerified: true,
          score: 5.0,
          reviewsCount: 128,
          activeClientsCount: 85,
        },
      },
      wallet: {
        create: { balance: 0 },
      },
    },
    update: {},
  });
  console.log('✓ AI Trainer created/verified');

  // 2. Create Default Admin
  const adminPhone = '09916390767';
  await prisma.user.upsert({
    where: { phone: adminPhone },
    create: {
      phone: adminPhone,
      username: 'admin',
      role: Role.ADMIN,
      profile: {
        create: {
          displayName: 'مدیر سامانه',
          points: 1000,
        },
      },
      wallet: {
        create: { balance: 1000000 },
      },
    },
    update: { role: Role.ADMIN },
  });
  console.log('✓ Admin account created/verified');

  // 3. Seed Achievements
  const achievements = [
    {
      code: 'FIRST_WORKOUT',
      title: 'اولین گام',
      description: 'ثبت اولین جلسه تمرینی در اپلیکیشن',
      category: 'WORKOUT',
      tier: 'برنزی',
      points: 20,
    },
    {
      code: 'STREAK_3',
      title: 'شروع استمرار',
      description: 'ورزش و فعالیت برای ۳ روز متوالی',
      category: 'GENERAL',
      tier: 'برنزی',
      points: 30,
    },
    {
      code: 'STREAK_7',
      title: 'هفته طلایی',
      description: 'ورزش و فعالیت برای ۷ روز متوالی',
      category: 'GENERAL',
      tier: 'نقره‌ای',
      points: 50,
    },
    {
      code: 'WORKOUT_10',
      title: 'آهن‌نورد',
      description: 'انجام و ثبت ۱۰ جلسه تمرینی کامل',
      category: 'WORKOUT',
      tier: 'نقره‌ای',
      points: 75,
    },
    {
      code: 'FIRST_MEAL',
      title: 'تغذیه سالم',
      description: 'ثبت اولین وعده غذایی روزانه',
      category: 'NUTRITION',
      tier: 'برنزی',
      points: 15,
    },
    {
      code: 'CHEST_MASTER',
      title: 'تخصص عضلات سینه',
      description: 'انجام ۵۰ ست حرکات سینه در طول دوره',
      category: 'WORKOUT',
      tier: 'طلایی',
      points: 100,
    },
  ];

  for (const ach of achievements) {
    await prisma.achievement.upsert({
      where: { code: ach.code },
      create: ach,
      update: ach,
    });
  }
  console.log(`✓ ${achievements.length} Achievements seeded`);

  // 4. Seed Exercises from v36_data.json and bulk meta
  const v36Path = path.resolve(__dirname, '../../v36_data.json');
  const bulkMetaPath = path.resolve(__dirname, '../../lib/services/exercises_bulk_meta.json');

  let metaMap: Record<string, any> = {};
  if (fs.existsSync(bulkMetaPath)) {
    try {
      const bulkJson = JSON.parse(fs.readFileSync(bulkMetaPath, 'utf8'));
      metaMap = bulkJson.exercises || {};
    } catch {}
  }

  if (fs.existsSync(v36Path)) {
    try {
      const v36 = JSON.parse(fs.readFileSync(v36Path, 'utf8'));
      const items = v36.items || [];
      let count = 0;

      for (const item of items) {
        const id = Number(item.id);
        const meta = metaMap[id.toString()] || {};

        const mainMuscle = item.classification?.main_muscle_label || item.classification?.main_muscle || 'عمومی';
        const difficulty = item.classification?.difficulty_label || 'متوسط';
        const equipment = (item.classification?.equipment_labels || []).join('، ') || 'دستگاه';

        await prisma.exercise.upsert({
          where: { id },
          create: {
            id,
            name: item.name_app || item.title || 'حرکت ورزشی',
            slug: item.slug_decoded || item.slug,
            aliases: (item.aliases || []).join(', '),
            shortDescription: item.description?.short,
            detailedDescription: item.description?.detailed,
            mainMuscle,
            difficulty,
            equipment,
            movementPattern: meta.movement_pattern || item.classification?.movement_pattern,
            targetArea: meta.target_area || item.classification?.target_area,
            muscleTargets: meta.muscle_targets || null,
            tips: [meta.tip_1, meta.tip_2, meta.tip_3].filter(Boolean),
            met: meta.met ? Number(meta.met) : 5.0,
            imageUrl: item.image_url || null,
            videoUrl: item.video_url || null,
          },
          update: {},
        });
        count++;
      }
      console.log(`✓ ${count} Exercises seeded from v36_data.json`);
    } catch (e) {
      console.error('Error seeding exercises:', e);
    }
  }

  // 5. Seed Foods from foods_bulk_meta.json
  const foodsPath = path.resolve(__dirname, '../../lib/services/foods_bulk_meta.json');
  if (fs.existsSync(foodsPath)) {
    try {
      const foodsData = JSON.parse(fs.readFileSync(foodsPath, 'utf8'));
      const foodItems = foodsData.foods || [];
      let foodCount = 0;

      for (const item of foodItems) {
        const name = item.name_app || item.title;
        if (!name) continue;

        const calories = Number(item.calories) || 0;
        const protein = Number(item.protein) || 0;
        const carbs = Number(item.carbohydrates) || 0;
        const fat = Number(item.fat) || 0;
        const servingSize = Number(item.serving_size_grams) || 100;

        const existing = await prisma.food.findFirst({ where: { name } });
        if (!existing) {
          await prisma.food.create({
            data: {
              name,
              category: item.category || item.food_group || 'متفرقه',
              calories,
              protein,
              carbs,
              fat,
              servingUnit: 'گرم',
              servingSize,
            },
          });
          foodCount++;
        }
      }
      console.log(`✓ ${foodCount} Iranian foods seeded from foods_bulk_meta.json`);
    } catch (e) {
      console.error('Error seeding foods:', e);
    }
  }

  console.log('--- Database Seeding Completed Successfully! ---');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
