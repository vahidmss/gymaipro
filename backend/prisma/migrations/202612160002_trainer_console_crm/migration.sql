-- Non-destructive Trainer Console CRM & Coaching Operations migration:
-- 1. trainer_client_notes: Private per-client coach CRM notes, categories, tags, pins
-- 2. trainer_check_ins: Structured weekly check-ins with biofeedback & trainer review status
-- 3. trainer_program_templates: Reusable trainer-owned workout & meal plan templates

CREATE TABLE IF NOT EXISTS "trainer_client_notes" (
  "id" TEXT NOT NULL,
  "trainerId" TEXT NOT NULL,
  "athleteId" TEXT NOT NULL,
  "category" TEXT NOT NULL DEFAULT 'general',
  "content" TEXT NOT NULL,
  "tags" JSONB,
  "isPinned" BOOLEAN NOT NULL DEFAULT false,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "trainer_client_notes_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "trainer_client_notes_trainerId_fkey" FOREIGN KEY ("trainerId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "trainer_client_notes_athleteId_fkey" FOREIGN KEY ("athleteId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "trainer_client_notes_trainerId_athleteId_isPinned_updatedAt_idx"
  ON "trainer_client_notes"("trainerId", "athleteId", "isPinned", "updatedAt");

CREATE TABLE IF NOT EXISTS "trainer_check_ins" (
  "id" TEXT NOT NULL,
  "trainerId" TEXT NOT NULL,
  "athleteId" TEXT NOT NULL,
  "submittedBy" TEXT NOT NULL DEFAULT 'athlete',
  "status" TEXT NOT NULL DEFAULT 'pending',
  "weightKg" DOUBLE PRECISION,
  "sleepQuality" INTEGER,
  "energyLevel" INTEGER,
  "sorenessLevel" INTEGER,
  "adherenceScore" INTEGER,
  "notes" TEXT,
  "photos" JSONB,
  "trainerFeedback" TEXT,
  "reviewedAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "trainer_check_ins_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "trainer_check_ins_trainerId_fkey" FOREIGN KEY ("trainerId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "trainer_check_ins_athleteId_fkey" FOREIGN KEY ("athleteId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "trainer_check_ins_trainerId_status_createdAt_idx"
  ON "trainer_check_ins"("trainerId", "status", "createdAt");

CREATE INDEX IF NOT EXISTS "trainer_check_ins_trainerId_athleteId_createdAt_idx"
  ON "trainer_check_ins"("trainerId", "athleteId", "createdAt");

CREATE TABLE IF NOT EXISTS "trainer_program_templates" (
  "id" TEXT NOT NULL,
  "trainerId" TEXT NOT NULL,
  "kind" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "description" TEXT,
  "goalTag" TEXT,
  "levelTag" TEXT,
  "durationWeeks" INTEGER NOT NULL DEFAULT 4,
  "payload" JSONB NOT NULL,
  "usageCount" INTEGER NOT NULL DEFAULT 0,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "trainer_program_templates_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "trainer_program_templates_trainerId_fkey" FOREIGN KEY ("trainerId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "trainer_program_templates_trainerId_kind_updatedAt_idx"
  ON "trainer_program_templates"("trainerId", "kind", "updatedAt");
