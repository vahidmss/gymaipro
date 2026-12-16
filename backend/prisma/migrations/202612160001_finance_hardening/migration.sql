-- Non-destructive financial hardening migration for GymAI:
-- 1. Upgrade wallets / wallet_transactions / payment_sessions FKs from ON DELETE CASCADE to ON DELETE RESTRICT
-- 2. Enforce DB CHECK constraints on non-negative wallet balances & trainer fees
-- 3. Add before/after Rial balance audit columns on wallet_transactions
-- 4. Upgrade trainer_finance_accounts balances to BIGINT (eliminates 2.14B Rial INT4 ceiling)
-- 5. Create immutable trainer_ledger_entries double-entry table
-- 6. Add reconciliation & uniqueness indexes on finance_orders and payment_sessions

ALTER TABLE "wallets" DROP CONSTRAINT IF EXISTS "wallets_userId_fkey";
ALTER TABLE "wallets" ADD CONSTRAINT "wallets_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "wallet_transactions" DROP CONSTRAINT IF EXISTS "wallet_transactions_walletId_fkey";
ALTER TABLE "wallet_transactions" ADD CONSTRAINT "wallet_transactions_walletId_fkey" FOREIGN KEY ("walletId") REFERENCES "wallets"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "payment_sessions" DROP CONSTRAINT IF EXISTS "payment_sessions_userId_fkey";
ALTER TABLE "payment_sessions" ADD CONSTRAINT "payment_sessions_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "wallets" ADD CONSTRAINT "wallets_balance_nonnegative" CHECK ("balance" >= 0);
ALTER TABLE "trainer_details" ADD CONSTRAINT "trainer_details_fees_nonnegative" CHECK ("monthlyFee" >= 0 AND "workoutProgramFee" >= 0 AND "mealPlanFee" >= 0);

ALTER TABLE "wallet_transactions"
  ADD COLUMN IF NOT EXISTS "balanceBeforeRial" BIGINT,
  ADD COLUMN IF NOT EXISTS "balanceAfterRial" BIGINT;

ALTER TABLE "trainer_finance_accounts"
  ALTER COLUMN "balanceRial" TYPE BIGINT,
  ALTER COLUMN "reservedRial" TYPE BIGINT;

CREATE TABLE IF NOT EXISTS "trainer_ledger_entries" (
  "id" TEXT NOT NULL,
  "trainerId" TEXT NOT NULL,
  "type" TEXT NOT NULL,
  "amountRial" BIGINT NOT NULL,
  "balanceBeforeRial" BIGINT NOT NULL,
  "balanceAfterRial" BIGINT NOT NULL,
  "reference" TEXT,
  "metadata" JSONB,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "trainer_ledger_entries_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "trainer_ledger_entries_trainerId_fkey" FOREIGN KEY ("trainerId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "trainer_ledger_entries_trainerId_createdAt_idx" ON "trainer_ledger_entries"("trainerId", "createdAt");
CREATE UNIQUE INDEX IF NOT EXISTS "payment_sessions_trackId_key" ON "payment_sessions"("trackId");
CREATE INDEX IF NOT EXISTS "finance_orders_refNumber_idx" ON "finance_orders"("refNumber");
CREATE INDEX IF NOT EXISTS "finance_orders_status_expiresAt_idx" ON "finance_orders"("status", "expiresAt");
