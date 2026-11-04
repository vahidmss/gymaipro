-- CreateTable
CREATE TABLE "finance_orders" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "requestKey" TEXT NOT NULL,
    "requestHash" TEXT NOT NULL,
    "kind" TEXT NOT NULL,
    "sku" TEXT,
    "trainerId" TEXT,
    "programId" TEXT,
    "serviceType" TEXT,
    "originalAmountRial" INTEGER NOT NULL,
    "amountRial" INTEGER NOT NULL,
    "discountAmountRial" INTEGER NOT NULL DEFAULT 0,
    "discountCodeId" TEXT,
    "gateway" TEXT NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'pending',
    "trackId" TEXT,
    "refNumber" TEXT,
    "snapshot" JSONB NOT NULL,
    "fulfilledAt" TIMESTAMP(3),
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "finance_orders_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "finance_subscriptions" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "planId" TEXT NOT NULL,
    "type" TEXT NOT NULL DEFAULT 'monthly',
    "status" TEXT NOT NULL DEFAULT 'active',
    "priceRial" INTEGER NOT NULL,
    "startDate" TIMESTAMP(3) NOT NULL,
    "expiryDate" TIMESTAMP(3) NOT NULL,
    "lastOrderId" TEXT NOT NULL,
    "renewalCount" INTEGER NOT NULL DEFAULT 0,
    "metadata" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "finance_subscriptions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "trainer_purchases" (
    "id" TEXT NOT NULL,
    "orderId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "trainerId" TEXT NOT NULL,
    "serviceType" TEXT NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'paid',
    "programStatus" TEXT NOT NULL DEFAULT 'not_started',
    "programId" TEXT,
    "expiryDate" TIMESTAMP(3) NOT NULL,
    "originalAmountRial" INTEGER NOT NULL,
    "amountRial" INTEGER NOT NULL,
    "commissionRial" INTEGER NOT NULL,
    "trainerAmountRial" INTEGER NOT NULL,
    "holdDays" INTEGER NOT NULL,
    "editWindowDays" INTEGER NOT NULL,
    "escrowStatus" TEXT NOT NULL DEFAULT 'in_platform',
    "programSentAt" TIMESTAMP(3),
    "editableUntil" TIMESTAMP(3),
    "releaseAt" TIMESTAMP(3),
    "releasedAt" TIMESTAMP(3),
    "frozenReason" TEXT,
    "firstUsageAt" TIMESTAMP(3),
    "metadata" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "trainer_purchases_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "trainer_finance_accounts" (
    "userId" TEXT NOT NULL,
    "balanceRial" INTEGER NOT NULL DEFAULT 0,
    "reservedRial" INTEGER NOT NULL DEFAULT 0,
    "isFrozen" BOOLEAN NOT NULL DEFAULT false,
    "freezeReason" TEXT,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "trainer_finance_accounts_pkey" PRIMARY KEY ("userId")
);

-- CreateTable
CREATE TABLE "finance_payouts" (
    "id" TEXT NOT NULL,
    "trainerId" TEXT NOT NULL,
    "requestKey" TEXT NOT NULL,
    "amountRial" INTEGER NOT NULL,
    "finalRial" INTEGER NOT NULL,
    "penaltyRial" INTEGER NOT NULL DEFAULT 0,
    "penaltyReason" TEXT,
    "status" TEXT NOT NULL DEFAULT 'pending',
    "cardNumber" TEXT NOT NULL,
    "cardOwnerName" TEXT NOT NULL,
    "bankName" TEXT,
    "adminNotes" TEXT,
    "reviewedBy" TEXT,
    "reviewedAt" TIMESTAMP(3),
    "completedAt" TIMESTAMP(3),
    "reference" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "finance_payouts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "finance_discounts" (
    "id" TEXT NOT NULL,
    "code" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT NOT NULL DEFAULT '',
    "type" TEXT NOT NULL,
    "value" DOUBLE PRECISION NOT NULL,
    "maxDiscountRial" INTEGER,
    "minPurchaseRial" INTEGER NOT NULL DEFAULT 0,
    "status" TEXT NOT NULL DEFAULT 'active',
    "maxTotalUsage" INTEGER,
    "maxUsagePerUser" INTEGER,
    "usedCount" INTEGER NOT NULL DEFAULT 0,
    "startDate" TIMESTAMP(3),
    "expiryDate" TIMESTAMP(3),
    "allowedUsers" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "blockedUsers" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "categories" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "newUsersOnly" BOOLEAN NOT NULL DEFAULT false,
    "createdBy" TEXT NOT NULL,
    "metadata" JSONB NOT NULL DEFAULT '{}',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "finance_discounts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "finance_settings" (
    "id" TEXT NOT NULL,
    "kind" TEXT NOT NULL,
    "key" TEXT NOT NULL,
    "data" JSONB NOT NULL,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdBy" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "finance_settings_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "finance_audit" (
    "id" TEXT NOT NULL,
    "actorId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "action" TEXT NOT NULL,
    "entityId" TEXT NOT NULL,
    "dedupeKey" TEXT,
    "data" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "finance_audit_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "feature_usage" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "feature" TEXT NOT NULL,
    "usageType" TEXT NOT NULL,
    "count" INTEGER NOT NULL DEFAULT 0,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "feature_usage_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "finance_orders_trackId_key" ON "finance_orders"("trackId");

-- CreateIndex
CREATE INDEX "finance_orders_trainerId_createdAt_idx" ON "finance_orders"("trainerId", "createdAt");

-- CreateIndex
CREATE INDEX "finance_orders_userId_createdAt_idx" ON "finance_orders"("userId", "createdAt");

-- CreateIndex
CREATE INDEX "finance_orders_discountCodeId_status_idx" ON "finance_orders"("discountCodeId", "status");

-- CreateIndex
CREATE UNIQUE INDEX "finance_orders_userId_requestKey_key" ON "finance_orders"("userId", "requestKey");

-- CreateIndex
CREATE INDEX "finance_subscriptions_userId_status_expiryDate_idx" ON "finance_subscriptions"("userId", "status", "expiryDate");

-- CreateIndex
CREATE UNIQUE INDEX "finance_subscriptions_userId_planId_key" ON "finance_subscriptions"("userId", "planId");

-- CreateIndex
CREATE UNIQUE INDEX "trainer_purchases_orderId_key" ON "trainer_purchases"("orderId");

-- CreateIndex
CREATE INDEX "trainer_purchases_trainerId_escrowStatus_releaseAt_idx" ON "trainer_purchases"("trainerId", "escrowStatus", "releaseAt");

-- CreateIndex
CREATE INDEX "trainer_purchases_userId_trainerId_status_idx" ON "trainer_purchases"("userId", "trainerId", "status");

-- CreateIndex
CREATE UNIQUE INDEX "finance_payouts_reference_key" ON "finance_payouts"("reference");

-- CreateIndex
CREATE INDEX "finance_payouts_trainerId_status_idx" ON "finance_payouts"("trainerId", "status");

-- CreateIndex
CREATE UNIQUE INDEX "finance_payouts_trainerId_requestKey_key" ON "finance_payouts"("trainerId", "requestKey");

-- CreateIndex
CREATE UNIQUE INDEX "finance_discounts_code_key" ON "finance_discounts"("code");

-- CreateIndex
CREATE INDEX "finance_settings_kind_key_isActive_idx" ON "finance_settings"("kind", "key", "isActive");

-- CreateIndex
CREATE UNIQUE INDEX "finance_audit_dedupeKey_key" ON "finance_audit"("dedupeKey");

-- CreateIndex
CREATE INDEX "finance_audit_userId_createdAt_idx" ON "finance_audit"("userId", "createdAt");

-- CreateIndex
CREATE INDEX "finance_audit_entityId_action_idx" ON "finance_audit"("entityId", "action");

-- CreateIndex
CREATE UNIQUE INDEX "feature_usage_userId_feature_usageType_key" ON "feature_usage"("userId", "feature", "usageType");

-- AddForeignKey
ALTER TABLE "finance_orders" ADD CONSTRAINT "finance_orders_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "finance_subscriptions" ADD CONSTRAINT "finance_subscriptions_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "trainer_purchases" ADD CONSTRAINT "trainer_purchases_orderId_fkey" FOREIGN KEY ("orderId") REFERENCES "finance_orders"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "trainer_purchases" ADD CONSTRAINT "trainer_purchases_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "trainer_purchases" ADD CONSTRAINT "trainer_purchases_trainerId_fkey" FOREIGN KEY ("trainerId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "trainer_finance_accounts" ADD CONSTRAINT "trainer_finance_accounts_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "finance_payouts" ADD CONSTRAINT "finance_payouts_trainerId_fkey" FOREIGN KEY ("trainerId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "feature_usage" ADD CONSTRAINT "feature_usage_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- Financial invariants also hold if a future code path bypasses the service.
ALTER TABLE "finance_orders" ADD CONSTRAINT "finance_order_amounts" CHECK
  ("amountRial" >= 0 AND "originalAmountRial" > 0 AND "discountAmountRial" >= 0
   AND "amountRial" + "discountAmountRial" = "originalAmountRial");
ALTER TABLE "trainer_purchases" ADD CONSTRAINT "trainer_purchase_split" CHECK
  ("amountRial" >= 0 AND "commissionRial" >= 0 AND "trainerAmountRial" >= 0
   AND "commissionRial" + "trainerAmountRial" = "amountRial"
   AND "holdDays" >= 0 AND "editWindowDays" >= 0);
ALTER TABLE "trainer_finance_accounts" ADD CONSTRAINT "trainer_account_funds" CHECK
  ("balanceRial" >= 0 AND "reservedRial" >= 0 AND "reservedRial" <= "balanceRial");
ALTER TABLE "finance_payouts" ADD CONSTRAINT "finance_payout_amounts" CHECK
  ("amountRial" > 0 AND "finalRial" >= 0 AND "penaltyRial" >= 0
   AND "finalRial" + "penaltyRial" = "amountRial");
ALTER TABLE "finance_discounts" ADD CONSTRAINT "finance_discount_value" CHECK
  ("value" > 0 AND "type" IN ('percentage','fixed') AND ("type" <> 'percentage' OR "value" <= 100)
   AND "usedCount" >= 0 AND "minPurchaseRial" >= 0
   AND ("maxTotalUsage" IS NULL OR "maxTotalUsage" > 0)
   AND ("maxUsagePerUser" IS NULL OR "maxUsagePerUser" > 0));
ALTER TABLE "feature_usage" ADD CONSTRAINT "feature_usage_nonnegative" CHECK ("count" >= 0);
