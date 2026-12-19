import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { FinanceStore } from "./finance.store";
import { FinanceService } from "./finance.service";
import {
  DEFAULT_COMMISSION,
  DEFAULT_PLAN,
  FinanceCatalog,
} from "./finance.catalog";
import {
  databasePage,
  integer,
  object,
  pageRows,
  text,
  walletRials,
} from "./finance.rules";

const iso = (date: Date | null | undefined) => date?.toISOString() ?? null;
export function subscriptionRow(r: any) {
  return {
    id: r.id,
    user_id: r.userId,
    type: r.type,
    status:
      r.status === "active" && r.expiryDate <= new Date()
        ? "expired"
        : r.status,
    price: r.priceRial,
    start_date: iso(r.startDate),
    expiry_date: iso(r.expiryDate),
    last_payment_date: iso(r.updatedAt),
    last_transaction_id: r.lastOrderId,
    renewal_count: r.renewalCount,
    auto_renewal: false,
    metadata: r.metadata,
    created_at: iso(r.createdAt),
    updated_at: iso(r.updatedAt),
  };
}
export function purchaseRow(r: any) {
  const now = new Date();
  const escrow =
    r.escrowStatus === "edit_window" &&
    r.editableUntil &&
    r.editableUntil <= now
      ? "hold"
      : r.escrowStatus;
  return {
    id: r.id,
    user_id: r.userId,
    trainer_id: r.trainerId,
    service_type: r.serviceType,
    status:
      ["paid", "active"].includes(r.status) && r.expiryDate <= now
        ? "expired"
        : r.status,
    original_amount: r.originalAmountRial,
    final_amount: r.amountRial,
    discount_amount: r.originalAmountRial - r.amountRial,
    discount_percentage: r.originalAmountRial
      ? ((r.originalAmountRial - r.amountRial) * 100) / r.originalAmountRial
      : 0,
    payment_transaction_id: r.orderId,
    purchase_date: iso(r.createdAt),
    expiry_date: iso(r.expiryDate),
    program_registration_date: iso(r.programSentAt),
    first_usage_date: iso(r.firstUsageAt),
    program_status: r.programStatus,
    program_response_time: r.programSentAt
      ? Math.max(
          0,
          Math.floor(
            (r.programSentAt.getTime() - r.createdAt.getTime()) / 1000,
          ),
        )
      : null,
    program_id: r.programId,
    trainer_delay_days: !r.programSentAt
      ? Math.max(
          0,
          Math.floor((now.getTime() - r.createdAt.getTime()) / 86400000) - 3,
        )
      : 0,
    earnings_status: escrow,
    escrow_status: escrow,
    earnings_escrow_status: escrow,
    trainer_share_amount: r.trainerAmountRial,
    platform_commission_amount: r.commissionRial,
    trainer_earnings_amount: r.trainerAmountRial,
    platform_revenue_amount: r.commissionRial,
    program_edit_until: iso(r.editableUntil),
    earnings_withdrawable_at: iso(r.releaseAt),
    earnings_hold_start_at: iso(r.editableUntil),
    program_sent_at: iso(r.programSentAt),
    editable_until: iso(r.editableUntil),
    earnings_release_at: iso(r.releaseAt),
    earnings_frozen: r.escrowStatus === "frozen",
    earnings_frozen_reason: r.frozenReason,
    metadata: r.metadata,
    buyer_name: r.user?.profile?.displayName || r.user?.username || "",
    buyer_phone: r.user?.phone || null,
    profiles: r.user
      ? {
          id: r.userId,
          first_name: r.user.profile?.firstName,
          last_name: r.user.profile?.lastName,
          username: r.user.username,
          avatar_url: r.user.profile?.avatarUrl,
        }
      : null,
    created_at: iso(r.createdAt),
    updated_at: iso(r.updatedAt),
  };
}
function maskCardNumber(card?: string | null): string | null {
  if (!card) return null;
  const digits = String(card).replace(/\D/g, "");
  if (digits.length < 8) return "****";
  return `${digits.slice(0, 4)}-****-****-${digits.slice(-4)}`;
}
export function payoutRow(r: any, revealCard = false) {
  const digits = String(r.cardNumber || "").replace(/\D/g, "");
  return {
    id: r.id,
    trainer_id: r.trainerId,
    amount: r.amountRial,
    final_amount: r.finalRial,
    penalty_amount: r.penaltyRial,
    penalty_reason: r.penaltyReason,
    status: r.status,
    card_number: revealCard ? r.cardNumber : maskCardNumber(r.cardNumber),
    card_last4: digits.length >= 4 ? digits.slice(-4) : null,
    card_owner_name: r.cardOwnerName,
    bank_name: r.bankName,
    admin_notes: r.adminNotes,
    reviewed_by: r.reviewedBy,
    reviewed_at: iso(r.reviewedAt),
    completed_at: iso(r.completedAt),
    reference: r.reference,
    created_at: iso(r.createdAt),
    updated_at: iso(r.updatedAt),
  };
}
export function discountRow(r: any) {
  return {
    id: r.id,
    code: r.code,
    title: r.title,
    description: r.description,
    type: r.type,
    value: r.value,
    status: r.status,
    is_active: r.status === "active",
    max_discount_amount: r.maxDiscountRial,
    min_purchase_amount: r.minPurchaseRial,
    usage_limit: r.maxUsagePerUser
      ? "perUser"
      : r.maxTotalUsage
        ? "total"
        : "unlimited",
    max_total_usage: r.maxTotalUsage,
    max_usage: r.maxTotalUsage,
    max_usage_per_user: r.maxUsagePerUser,
    used_count: r.usedCount,
    start_date: iso(r.startDate),
    expiry_date: iso(r.expiryDate),
    allowed_users: r.allowedUsers,
    blocked_users: r.blockedUsers,
    applicable_categories: r.categories,
    new_users_only: r.newUsersOnly,
    combinable: false,
    created_by: r.createdBy,
    metadata: r.metadata,
    created_at: iso(r.createdAt),
    updated_at: iso(r.updatedAt),
  };
}

@Injectable()
export class FinanceResources {
  constructor(
    private store: FinanceStore,
    private finance: FinanceService,
    private catalog: FinanceCatalog,
  ) {}
  orderRow(r: any) {
    const snap = object(r.snapshot);
    return {
      id: r.id,
      user_id: r.userId,
      amount: r.originalAmountRial,
      final_amount: r.amountRial,
      discount_amount: r.discountAmountRial,
      discount_code: snap.discount_code,
      type:
        r.kind === "COACH_PLAN"
          ? "subscription"
          : r.kind === "WALLET_TOPUP"
            ? "walletCharge"
            : "trainerService",
      status: r.status,
      payment_method: r.gateway === "WALLET" ? "wallet" : "direct",
      gateway: r.gateway.toLowerCase(),
      description: snap.title || "",
      gateway_transaction_id: r.refNumber,
      gateway_tracking_code: r.trackId,
      metadata: {
        ...snap,
        kind:
          r.kind === "COACH_PLAN"
            ? "coach_plan"
            : r.kind === "PROGRAM_RENEWAL"
              ? "program_renewal"
              : r.kind === "WALLET_TOPUP"
                ? "wallet_charge"
                : "trainer_service",
        trainer_id: r.trainerId,
        service_type: r.serviceType,
        program_id: r.programId,
        plan_id: r.sku,
      },
      created_at: iso(r.createdAt),
      updated_at: iso(r.updatedAt),
      completed_at: iso(r.fulfilledAt),
      expires_at: iso(r.expiresAt),
    };
  }
  async wallet(actor: string, q: any = {}) {
    const target = q.user_id || actor;
    await this.store.visible(actor, target);
    if (q.all === "true") await this.store.admin(actor);
    const rows =
      q.all === "true"
        ? await this.store.prisma.wallet.findMany({
            orderBy: { updatedAt: "desc" },
            take: Math.min(500, Math.max(1, Number(q.limit) || 200)),
          })
        : [
            await this.store.prisma.wallet.upsert({
              where: { userId: target },
              create: { userId: target },
              update: {},
            }),
          ];
    if (!rows.length) return [];

    // Constant-time batched aggregates (eliminates N+1 query bomb when all=true)
    const userIds = rows.map((r) => r.userId);
    const walletIds = rows.map((r) => r.id);
    const [topupGroups, legacyGroups, spentGroups, trainerAccounts, trainerSales] =
      await Promise.all([
        this.store.prisma.financeOrder.groupBy({
          by: ["userId"],
          where: {
            userId: { in: userIds },
            kind: "WALLET_TOPUP",
            status: "completed",
          },
          _sum: { amountRial: true },
        }),
        this.store.prisma.paymentSession.groupBy({
          by: ["userId"],
          where: {
            userId: { in: userIds },
            orderType: "WALLET_TOPUP",
            status: "SUCCESS",
          },
          _sum: { amount: true },
        }),
        this.store.prisma.walletTransaction.groupBy({
          by: ["walletId"],
          where: {
            walletId: { in: walletIds },
            status: "SUCCESS",
            amount: { lt: 0 },
            type: {
              in: [
                "PROGRAM_PURCHASE",
                "MEAL_PURCHASE",
                "AI_PURCHASE",
                "TRAINER_SUBSCRIPTION",
              ],
            },
          },
          _sum: { amount: true },
        }),
        this.store.prisma.trainerFinanceAccount.findMany({
          where: { userId: { in: userIds } },
        }),
        this.store.prisma.trainerPurchase.groupBy({
          by: ["trainerId"],
          where: {
            trainerId: { in: userIds },
            order: { status: "completed" },
          },
          _sum: { trainerAmountRial: true },
        }),
      ]);

    const topupMap = new Map(topupGroups.map((g) => [g.userId, g._sum.amountRial || 0]));
    const legacyMap = new Map(legacyGroups.map((g) => [g.userId, g._sum.amount || 0]));
    const spentMap = new Map(spentGroups.map((g) => [g.walletId, g._sum.amount || 0]));
    const accountMap = new Map(trainerAccounts.map((a) => [a.userId, a]));
    const salesMap = new Map(
      trainerSales.map((g) => [g.trainerId, g._sum.trainerAmountRial || 0] as const),
    );

    const results = rows.map((r) => {
      const balance = walletRials(r.balance);
      const acct = accountMap.get(r.userId);
      const withdrawable =
        acct && !acct.isFrozen
          ? Math.max(0, Number(acct.balanceRial) - Number(acct.reservedRial))
          : 0;
      return {
        id: r.id,
        user_id: r.userId,
        balance,
        available_balance: r.isFrozen ? 0 : balance,
        blocked_balance: r.isFrozen ? balance : 0,
        total_charged:
          (topupMap.get(r.userId) || 0) +
          Math.round((legacyMap.get(r.userId) || 0) * 10),
        total_spent: Math.round(-(spentMap.get(r.id) || 0) * 10),
        trainer_earnings: salesMap.get(r.userId) || 0,
        trainer_withdrawable: withdrawable,
        is_active: !r.isFrozen,
        is_verified: true,
        minimum_balance: 0,
        maximum_balance: 1_000_000_000,
        created_at: iso(r.createdAt),
        updated_at: iso(r.updatedAt),
      };
    });
    return pageRows(results, q, [
      "id",
      "user_id",
      "balance",
      "available_balance",
      "total_charged",
      "total_spent",
    ]);
  }
  async list(actor: string, kind: string, q: Record<string, string> = {}) {
    const user = await this.store.user(this.store.prisma, actor);
    const admin = user.role === "ADMIN";
    const target = q.user_id || actor;
    const permitted = [
      "id",
      "user_id",
      "status",
      "trainer_id",
      "service_type",
      "program_status",
      "plan_id",
      "is_active",
      "type",
      "feature_name",
      "usage_type",
      "payment_transaction_id",
      "transaction_id",
      "created_at",
      "expiry_date",
    ];
    let rows: any[];
    let paged = false;
    const commonFields = {
      id: "id",
      user_id: "userId",
      created_at: "createdAt",
      updated_at: "updatedAt",
    };
    const take = 10000; // bounded local inventory; endpoints expose pagination below.
    if (kind === "wallets")
      return this.wallet(actor, {
        ...q,
        ...(admin && !q.user_id ? { all: "true" } : {}),
      });
    if (kind === "wallet_transactions") {
      if (q.wallet_id) {
        const w = await this.store.prisma.wallet.findUnique({
          where: { id: q.wallet_id },
        });
        if (!w || (!admin && w.userId !== actor)) throw new NotFoundException();
      }
      if (!admin && target !== actor) throw new ForbiddenException();
      rows = (
        await this.store.prisma.walletTransaction.findMany({
          where: {
            wallet: {
              ...(admin && !q.user_id && !q.wallet_id
                ? {}
                : { userId: target }),
            },
            ...(q.wallet_id ? { walletId: q.wallet_id } : {}),
          },
          include: { wallet: true },
          orderBy: { createdAt: "desc" },
          take,
        })
      ).map((r) => ({
        id: r.id,
        wallet_id: r.walletId,
        user_id: r.wallet.userId,
        type: r.amount >= 0 ? "charge" : "payment",
        amount: Math.abs(Math.round(r.amount * 10)),
        balance_before:
          r.balanceBeforeRial != null ? Number(r.balanceBeforeRial) : 0,
        balance_after:
          r.balanceAfterRial != null ? Number(r.balanceAfterRial) : 0,
        description: r.description || "",
        reference_id: r.trackingCode,
        created_at: iso(r.createdAt),
        metadata: { native_type: r.type, status: r.status },
      }));
    } else if (["payment_transactions", "payment_sessions"].includes(kind)) {
      if (!admin && q.user_id && q.user_id !== actor && q.trainer_id !== actor)
        throw new ForbiddenException();
      const scope: any = admin
        ? {}
        : { OR: [{ userId: actor }, { trainerId: actor }] };
      const query = { ...q };
      const type = {
        subscription: "COACH_PLAN",
        walletCharge: "WALLET_TOPUP",
        trainerService: "TRAINER_SERVICE",
      }[q.type];
      const method = q.payment_method;
      if (method && !["wallet", "direct"].includes(method)) {
        throw new BadRequestException("روش پرداخت معتبر نیست");
      }
      const page = databasePage(query, {
        ...commonFields,
        transaction_id: "id",
        order_id: "id",
        trainer_id: "trainerId",
        status: "status",
        plan_id: "sku",
        amount: "amountRial",
      });
      paged = true;
      rows = (
        await this.store.prisma.financeOrder.findMany({
          ...page,
          where: {
            AND: [
              scope,
              page.where,
              ...(type ? [{ kind: type }] : []),
              ...(method
                ? [{ gateway: method === "wallet" ? "WALLET" : "ZIBAL" }]
                : []),
            ],
          },
        } as any)
      ).map((r) =>
        kind === "payment_transactions"
          ? this.orderRow(r)
          : {
              ...this.orderRow(r),
              order_id: r.id,
              session_type:
                r.kind === "WALLET_TOPUP" ? "wallet_charge" : "direct_payment",
              track_id: r.trackId,
              payment_url: r.trackId
                ? this.finance.paymentStartUrl(r.trackId)
                : null,
            },
      );
    } else if (kind === "subscriptions") {
      if (!admin && target !== actor) throw new ForbiddenException();
      const query = { ...q };
      delete query.status;
      const page = databasePage(query, {
        ...commonFields,
        plan_id: "planId",
        expiry_date: "expiryDate",
        type: "type",
        amount: "priceRial",
      });
      const status =
        q.status === "expired"
          ? { status: "active", expiryDate: { lte: new Date() } }
          : q.status === "active"
            ? { status: "active", expiryDate: { gt: new Date() } }
            : q.status
              ? { status: q.status }
              : {};
      paged = true;
      rows = (
        await this.store.prisma.financeSubscription.findMany({
          ...page,
          where: {
            AND: [
              admin && !q.user_id ? {} : { userId: target },
              page.where,
              status,
            ],
          },
        } as any)
      ).map(subscriptionRow);
    } else if (kind === "trainer_subscriptions") {
      if (!admin && q.trainer_id && q.trainer_id !== actor && target !== actor)
        throw new ForbiddenException();
      const scope = admin
        ? {}
        : { OR: [{ userId: actor }, { trainerId: actor }] };
      // Materialize clock-derived states before filtering, so delayed/expired
      // lists and the returned rows agree without trusting a device clock.
      await this.store.transaction(async (tx) => {
        await tx.trainerPurchase.updateMany({
          where: {
            ...scope,
            status: { in: ["paid", "active"] },
            expiryDate: { lte: new Date() },
          },
          data: { status: "expired" },
        });
        await tx.trainerPurchase.updateMany({
          where: {
            ...scope,
            status: { in: ["paid", "active"] },
            programSentAt: null,
            programStatus: "not_started",
            createdAt: { lt: new Date(Date.now() - 3 * 86400000) },
          },
          data: { programStatus: "delayed" },
        });
      });
      const page = databasePage(q, {
        ...commonFields,
        trainer_id: "trainerId",
        service_type: "serviceType",
        status: "status",
        program_status: "programStatus",
        payment_transaction_id: "orderId",
        expiry_date: "expiryDate",
        purchase_date: "createdAt",
        amount: "amountRial",
      });
      paged = true;
      rows = (
        await this.store.prisma.trainerPurchase.findMany({
          ...page,
          where: {
            AND: [scope, page.where],
          },
          include: { user: { include: { profile: true } } },
        } as any)
      ).map(purchaseRow);
    } else if (kind === "payout_requests") {
      if (!admin && q.trainer_id && q.trainer_id !== actor)
        throw new ForbiddenException();
      const page = databasePage(q, {
        id: "id",
        trainer_id: "trainerId",
        status: "status",
        created_at: "createdAt",
        updated_at: "updatedAt",
        amount: "amountRial",
      });
      paged = true;
      rows = (
        await this.store.prisma.financePayout.findMany({
          ...page,
          where: { AND: [admin ? {} : { trainerId: actor }, page.where] },
        } as any)
      ).map((r) => payoutRow(r, admin));
    } else if (
      kind === "ai_coach_plan_prices" ||
      kind === "commission_settings"
    ) {
      const settingKind =
        kind === "commission_settings" ? "commission" : "plan";
      const found = await this.store.prisma.financeSetting.findMany({
        where: { kind: settingKind, ...(!admin ? { isActive: true } : {}) },
        orderBy: { createdAt: "desc" },
        take: 1000,
      });
      rows = found.map((r) => ({
        ...object(r.data),
        id: r.id,
        is_active: r.isActive,
        created_by: r.createdBy,
        created_at: iso(r.createdAt),
        updated_at: iso(r.updatedAt),
      }));
      if (
        !rows.length &&
        !(await this.store.prisma.financeSetting.count({
          where: { kind: settingKind },
        }))
      )
        rows = [
          {
            ...(settingKind === "commission"
              ? DEFAULT_COMMISSION
              : DEFAULT_PLAN),
            id: `default-${settingKind}`,
            is_active: true,
            created_at: new Date(0).toISOString(),
            updated_at: new Date(0).toISOString(),
          },
        ];
    } else if (kind === "discount_codes") {
      // Discount audiences and restrictions are administrative data. Customers
      // validate a known code via a quote; they cannot enumerate private offers.
      await this.store.admin(actor);
      rows = (
        await this.store.prisma.financeDiscount.findMany({
          orderBy: { createdAt: "desc" },
          take,
        })
      ).map(discountRow);
    } else if (kind === "user_feature_usage") {
      if (!admin && target !== actor) throw new ForbiddenException();
      rows = (
        await this.store.prisma.featureUsage.findMany({
          where: admin && q.user_id ? { userId: target } : { userId: actor },
          take: 100,
        })
      ).map((r) => ({
        id: r.id,
        user_id: r.userId,
        feature_name: r.feature,
        usage_type: r.usageType,
        usage_count: r.count,
        updated_at: iso(r.updatedAt),
      }));
    } else if (kind === "platform_revenue") {
      if (
        !admin &&
        (user.role !== "TRAINER" || (q.trainer_id && q.trainer_id !== actor))
      )
        throw new ForbiddenException();
      rows = (
        await this.store.prisma.trainerPurchase.findMany({
          where: {
            order: { status: "completed" },
            ...(!admin ? { trainerId: actor } : {}),
          },
          orderBy: { createdAt: "desc" },
          take,
        })
      ).map((r) => ({
        id: r.id,
        trainer_id: r.trainerId,
        subscription_id: r.id,
        transaction_id: r.orderId,
        amount: r.commissionRial,
        created_at: iso(r.createdAt),
      }));
    } else if (
      [
        "admin_wallet_actions",
        "trainer_escrow_admin_actions",
        "subscription_history",
        "discount_usages",
      ].includes(kind)
    ) {
      if (kind.endsWith("admin_actions") || kind === "admin_wallet_actions")
        await this.store.admin(actor);
      if (!admin && target !== actor) throw new ForbiddenException();
      const actions: Record<string, string[]> = {
        admin_wallet_actions: ["admin_wallet"],
        trainer_escrow_admin_actions: [
          "escrow_freeze",
          "escrow_unfreeze",
          "escrow_release",
          "payout_blocked",
          "payout_unblocked",
        ],
        subscription_history: [
          "subscription_purchase",
          "subscription_cancelled",
          "subscription_extended",
          "subscription_started",
        ],
        discount_usages: ["order_completed"],
      };
      if (kind === "discount_usages") {
        rows = (
          await this.store.prisma.financeOrder.findMany({
            where: {
              ...(admin ? {} : { userId: actor }),
              discountCodeId: { not: null },
              status: "completed",
            },
            take,
          })
        ).map((r) => ({
          id: r.id,
          discount_code_id: r.discountCodeId,
          user_id: r.userId,
          transaction_id: r.id,
          original_amount: r.originalAmountRial,
          discount_amount: r.discountAmountRial,
          used_at: iso(r.createdAt),
          created_at: iso(r.createdAt),
        }));
      } else
        rows = (
          await this.store.prisma.financeAudit.findMany({
            where: {
              action: { in: actions[kind] },
              ...(admin ? {} : { userId: actor }),
            },
            take,
            orderBy: { createdAt: "desc" },
          })
        ).map((r) => {
          const data = object(r.data);
          return {
            ...data,
            id: r.id,
            user_id: r.userId,
            target_user_id: r.userId,
            action: r.action,
            action_type: data.action_type || data.mode || r.action,
            description: data.description || data.reason || "",
            balance_after: data.balance_after ?? (data.balance_before != null && data.amount != null ? Number(data.balance_before) + Number(data.amount) : undefined),
            subscription_id: r.entityId,
            admin_id: r.actorId,
            created_at: iso(r.createdAt),
          };
        });
    } else throw new NotFoundException("منبع مالی ناشناخته است");
    return paged
      ? rows
      : pageRows(rows, q, [
          ...permitted,
          "subscription_id",
          "discount_code_id",
          "code",
          "session_type",
          "order_id",
          "action_type",
          "target_user_id",
          "used_at",
        ]);
  }
  async saveDiscount(actor: string, body: any, id?: string) {
    await this.store.admin(actor);
    return this.store.transaction(async (tx) => {
      await this.store.admin(actor, tx);
      const old = id
        ? await tx.financeDiscount.findUnique({ where: { id } })
        : null;
      if (id && !old) throw new NotFoundException();
      const b = { ...(old ? discountRow(old) : {}), ...body };
      if (typeof body.is_active === "boolean" && body.status === undefined) {
        b.status = body.is_active ? "active" : "inactive";
      }
      if (body.max_usage !== undefined && body.max_total_usage === undefined) {
        b.max_total_usage = body.max_usage;
      }
      const code = text(b.code, "کد", 64).toUpperCase();
      if (
        !/^[A-Z0-9_-]{3,64}$/.test(code) ||
        !["percentage", "fixed"].includes(b.type)
      )
        throw new BadRequestException("کد یا نوع تخفیف نامعتبر است");
      if (!["active", "inactive"].includes(b.status || "active"))
        throw new BadRequestException("وضعیت تخفیف نامعتبر است");
      const value =
        b.type === "percentage"
          ? Number(b.value)
          : integer(b.value, "تخفیف", 1);
      if (
        !Number.isFinite(value) ||
        value <= 0 ||
        (b.type === "percentage" && value > 100)
      )
        throw new BadRequestException();
      const optionalInt = (v: any, label: string, min = 1) =>
        v == null ? null : integer(v, label, min);
      const date = (v: any) => {
        if (v == null) return null;
        const d = new Date(v);
        if (!Number.isFinite(d.getTime()))
          throw new BadRequestException("تاریخ نامعتبر");
        return d;
      };
      const strings = (v: any) => {
        if (v == null) return [];
        if (!Array.isArray(v) || v.length > 1000)
          throw new BadRequestException();
        return v.map((x) => text(x, "محدودیت", 100));
      };
      const data = {
        code,
        title: text(b.title, "عنوان"),
        description: text(b.description || "", "توضیحات", 2000, 0),
        type: b.type,
        value,
        maxDiscountRial: optionalInt(b.max_discount_amount, "سقف تخفیف"),
        minPurchaseRial: integer(b.min_purchase_amount || 0, "حداقل خرید"),
        status: b.status || "active",
        maxTotalUsage: optionalInt(b.max_total_usage, "تعداد کل"),
        maxUsagePerUser: optionalInt(b.max_usage_per_user, "تعداد هر کاربر"),
        startDate: date(b.start_date),
        expiryDate: date(b.expiry_date),
        allowedUsers: strings(b.allowed_users),
        blockedUsers: strings(b.blocked_users),
        categories: strings(b.applicable_categories),
        newUsersOnly: b.new_users_only === true,
        createdBy: old?.createdBy || actor,
      };
      if (
        data.startDate &&
        data.expiryDate &&
        data.startDate >= data.expiryDate
      )
        throw new BadRequestException("بازه زمانی نامعتبر");
      if (
        data.expiryDate &&
        (!id || body.expiry_date !== undefined) &&
        data.expiryDate.getTime() <= Date.now()
      )
        throw new BadRequestException("تاریخ انقضا باید در آینده باشد");
      const duplicate = await tx.financeDiscount.findFirst({
        where: { code, ...(id ? { NOT: { id } } : {}) },
        select: { id: true },
      });
      if (duplicate)
        throw new ConflictException("کد تخفیف با این نام قبلاً ثبت شده است");
      const row = id
        ? await tx.financeDiscount.update({ where: { id }, data })
        : await tx.financeDiscount.create({ data });
      await this.store.audit(tx, actor, actor, "discount_changed", row.id, {
        code,
        before: old ? discountRow(old) : {},
        after: discountRow(row),
      });
      return discountRow(row);
    });
  }
  async escrowOverview(actor: string, q: any) {
    await this.store.admin(actor);
    await this.finance.refreshEscrow(actor);
    const where: any = {
      order: { status: "completed" },
      ...(q.trainer_id ? { trainerId: q.trainer_id } : {}),
    };
    if (q.start_date || q.end_date) {
      const start = q.start_date ? new Date(q.start_date) : undefined;
      const end = q.end_date ? new Date(q.end_date) : undefined;
      if (
        (start && !Number.isFinite(start.getTime())) ||
        (end && !Number.isFinite(end.getTime()))
      )
        throw new BadRequestException("تاریخ نامعتبر");
      where.createdAt = {
        ...(start ? { gte: start } : {}),
        ...(end ? { lte: end } : {}),
      };
    }
    if (q.status) where.escrowStatus = q.status;
    const [rows, groups, accounts, count] = await Promise.all([
      this.store.prisma.trainerPurchase.findMany({
        where,
        include: {
          user: { include: { profile: true } },
          trainer: { include: { profile: true } },
        },
        orderBy: { createdAt: "desc" },
        take: 1000,
      }),
      this.store.prisma.trainerPurchase.groupBy({
        by: ["escrowStatus"],
        where,
        _sum: {
          amountRial: true,
          trainerAmountRial: true,
          commissionRial: true,
        },
      }),
      this.store.prisma.trainerFinanceAccount.findMany({
        where: q.trainer_id ? { userId: q.trainer_id } : {},
      }),
      this.store.prisma.trainerPurchase.count({ where }),
    ]);
    const summary: Record<string, number> = {
      total_gross: 0,
      total_commission: 0,
      total_trainer_share: 0,
      in_platform: 0,
      in_edit_window: 0,
      in_hold: 0,
      withdrawable: accounts
        .filter((a) => !a.isFrozen)
        .reduce((n, a) => n + Number(a.balanceRial) - Number(a.reservedRial), 0),
      frozen: 0,
      count,
    };
    for (const g of groups) {
      summary.total_gross += g._sum.amountRial || 0;
      summary.total_commission += g._sum.commissionRial || 0;
      summary.total_trainer_share += g._sum.trainerAmountRial || 0;
      const key = (
        {
          in_platform: "in_platform",
          edit_window: "in_edit_window",
          hold: "in_hold",
          frozen: "frozen",
        } as any
      )[g.escrowStatus];
      if (key) summary[key] += g._sum.trainerAmountRial || 0;
    }
    return {
      items: rows.map((r) => ({
        ...purchaseRow(r),
        buyer: purchaseRow(r).profiles,
        trainer: {
          id: r.trainerId,
          first_name: r.trainer.profile?.firstName,
          last_name: r.trainer.profile?.lastName,
          username: r.trainer.username,
        },
      })),
      summary,
      has_more: count > rows.length,
    };
  }
  async validateDiscount(actor: string, body: any) {
    const amount = integer(body.originalAmount, "مبلغ", 1);
    try {
      return await this.store.transaction(async (tx) => {
        await this.store.user(tx, actor);
        const result = await this.catalog.discount(
          tx,
          actor,
          text(body.code, "کد", 64).toUpperCase(),
          amount,
          body.category || "preview",
          true,
        );
        const row = result.row;
        return {
          valid: true,
          discount_amount: result.amount,
          final_amount: amount - result.amount,
          original_amount: amount,
          code: row.code,
          discount_code: {
            id: row.id,
            code: row.code,
            title: row.title,
            description: row.description,
            type: row.type,
            value: row.value,
            max_discount_amount: row.maxDiscountRial,
            min_purchase_amount: row.minPurchaseRial,
            status: "active",
            created_by: "",
            created_at: row.createdAt.toISOString(),
            updated_at: row.updatedAt.toISOString(),
          },
        };
      });
    } catch (error) {
      if (error instanceof BadRequestException)
        return { valid: false, error: error.message };
      throw error;
    }
  }
  async walletAdmin(actor: string, owner: string, body: any) {
    await this.store.admin(actor);
    const key = text(body.requestKey, "شناسه درخواست", 120, 8);
    const reason = text(body.reason, "علت", 1000);
    const mode = body.mode || "credit";
    if (!["credit", "set", "freeze", "unfreeze"].includes(mode))
      throw new BadRequestException();
    const rawAmount = body.amountRial !== undefined ? body.amountRial : body.amount;
    const value = ["credit", "set"].includes(mode)
      ? integer(rawAmount, "مبلغ", mode === "set" ? 0 : 1)
      : 0;
    await this.store.transaction(async (tx) => {
      await this.store.admin(actor, tx);
      await this.store.user(tx, owner);
      const dedupeKey = `admin-wallet:${actor}:${key}`;
      const previous = await tx.financeAudit.findUnique({
        where: { dedupeKey },
      });
      if (previous) {
        const b = object(previous.data);
        if (
          previous.userId !== owner ||
          b.mode !== mode ||
          b.request_amount !== value
        )
          throw new BadRequestException("شناسه درخواست متفاوت است");
        return;
      }
      const wallet = await tx.wallet.upsert({
        where: { userId: owner },
        create: { userId: owner },
        update: {},
      });
      await tx.$queryRaw`SELECT id FROM wallets WHERE id = ${wallet.id} FOR UPDATE`;
      const current = await tx.wallet.findUniqueOrThrow({
        where: { id: wallet.id },
      });
      const before = walletRials(current.balance);
      const delta = mode === "set" ? value - before : mode === "credit" ? value : 0;
      const after = before + delta;
      if (["freeze", "unfreeze"].includes(mode))
        await tx.wallet.update({
          where: { id: wallet.id },
          data: { isFrozen: mode === "freeze" },
        });
      else
        await this.store.walletDelta(
          tx,
          owner,
          delta,
          "ADMIN_ADJUSTMENT",
          reason,
          key,
        );
      await this.store.audit(
        tx,
        actor,
        owner,
        "admin_wallet",
        wallet.id,
        {
          mode,
          action_type: mode === "credit" ? "manual_charge" : mode === "set" ? "balance_adjustment" : mode,
          target_user_id: owner,
          reason,
          description: reason,
          request_amount: value,
          amount: delta,
          balance_before: before,
          balance_after: after,
        },
        dedupeKey,
      );
    }, `wallet:${owner}`);
    this.store.changed(owner);
    return { success: true };
  }
}
