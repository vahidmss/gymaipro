-- Additive migration: keep all existing users, documents and log history.
ALTER TABLE "users" ADD COLUMN "isSystem" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "profiles" ADD COLUMN "activeWorkoutProgramId" TEXT,
  ADD COLUMN "activeSessionDate" DATE;
ALTER TABLE "exercises" ADD COLUMN "catalogData" JSONB;
ALTER TABLE "foods" ADD COLUMN "slug" TEXT, ADD COLUMN "catalogData" JSONB;
ALTER TABLE "workout_programs" ADD COLUMN "sourceKey" TEXT;
CREATE UNIQUE INDEX "foods_slug_key" ON "foods"("slug");
CREATE UNIQUE INDEX "workout_programs_athleteId_sourceKey_key" ON "workout_programs"("athleteId", "sourceKey");
ALTER TABLE "profiles" ADD CONSTRAINT "profiles_activeWorkoutProgramId_fkey"
  FOREIGN KEY ("activeWorkoutProgramId") REFERENCES "workout_programs"("id") ON DELETE SET NULL ON UPDATE CASCADE;
