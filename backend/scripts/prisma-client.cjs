// Shared by local checks and disposable integration fixtures. Never log the URL.
const { PrismaClient } = require('@prisma/client');
const { PrismaPg } = require('@prisma/adapter-pg');

function createPrismaClient(options = {}) {
  return new PrismaClient({
    ...options,
    adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }),
  });
}

module.exports = { createPrismaClient };
