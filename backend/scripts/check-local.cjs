require('dotenv').config();
const { createPrismaClient } = require('./prisma-client.cjs');
const prisma = createPrismaClient({ log: [] });
(async () => {
  try {
    const url = new URL(process.env.DATABASE_URL);
    console.log(`PostgreSQL target: ${url.hostname}:${url.port || 5432}/${decodeURIComponent(url.pathname.slice(1))}`);
    await prisma.$connect();
    await prisma.$queryRawUnsafe('SELECT 1');
    console.log('Database connection: OK');
    for (const name of ['user', 'profile', 'workoutDailyLog', 'foodDailyLog']) {
      await prisma[name].count();
      console.log(`${name}: OK`);
    }
  } catch (error) {
    const code = error.errorCode || error.code || error.name;
    const reasons = {
      P1000: 'PostgreSQL rejected the configured username/password. Update backend/.env.',
      P1001: 'PostgreSQL is not reachable at the configured host/port.',
      P1003: 'The configured database does not exist.',
      P2021: 'Required tables are missing. Apply the Prisma migrations.',
      P2022: 'Required columns are missing. Apply the Prisma migrations.',
    };
    console.error(`Local check failed [${code}]: ${reasons[code] || 'Check DATABASE_URL and Prisma migrations.'}`);
    process.exitCode = 1;
  } finally {
    await prisma.$disconnect();
  }
})();
