-- Athlete Hub: daily water logs + user custom foods (idempotent)

CREATE TABLE IF NOT EXISTS "water_daily_logs" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "logDate" DATE NOT NULL,
  "amountMl" INTEGER NOT NULL DEFAULT 0,
  "targetMl" INTEGER NOT NULL DEFAULT 2500,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "water_daily_logs_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "water_daily_logs_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE UNIQUE INDEX IF NOT EXISTS "water_daily_logs_userId_logDate_key"
  ON "water_daily_logs" ("userId", "logDate");

ALTER TABLE "foods"
  ADD COLUMN IF NOT EXISTS "isCustom" BOOLEAN NOT NULL DEFAULT false;

ALTER TABLE "foods"
  ADD COLUMN IF NOT EXISTS "createdByUserId" TEXT;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'foods_createdByUserId_fkey'
  ) THEN
    ALTER TABLE "foods"
      ADD CONSTRAINT "foods_createdByUserId_fkey"
      FOREIGN KEY ("createdByUserId") REFERENCES "users"("id")
      ON DELETE CASCADE ON UPDATE CASCADE;
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS "foods_createdByUserId_idx"
  ON "foods" ("createdByUserId");
