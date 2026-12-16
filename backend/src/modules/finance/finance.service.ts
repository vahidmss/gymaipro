import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from "@nestjs/common";
import { randomUUID } from "node:crypto";
import { FinanceOrder, Prisma } from "@prisma/client";
import { FinanceStore, FinanceTx } from "./finance.store";
import { FinanceCatalog } from "./finance.catalog";
import {
  addDays,
  cart,
  cartHash,
  integer,
  object,
  splitAmount,
  text,
} from "./finance.rules";
import { ZibalGateway } from "./zibal.gateway";

@Injectable()
export class FinanceService {
  constructor(
    readonly store: FinanceStore,
    private catalog: FinanceCatalog,
    private gateway: ZibalGateway,
  ) {}

  async quote(user: string, body: any) {
    return this.store.transaction(async (tx) => {
      const q = await this.catalog.quote(tx, user, cart(body));
      return {
        original_amount: q.originalAmountRial,
        final_amount: q.amountRial,
        discount_amount: q.discountAmountRial,
        ...q.snapshot,
      };
    });
  }
  async checkout(user: string, body: any) {
    const input = cart(body);
    const requestKey = text(body.requestKey, "شناسه درخواست", 120, 8);
    const hash = cartHash(input);
    const prepared = await this.store.transaction(async (tx) => {
      await this.store.user(tx, user);
      const old = await tx.financeOrder.findUnique({
        where: { userId_requestKey: { userId: user, requestKey } },
      });
      if (old) {
        if (old.requestHash !== hash)
          throw new BadRequestException(
            "شناسه درخواست برای خرید دیگری استفاده شده است",
          );
        return { row: old, initiate: false };
      }
      const activeIntents = await tx.financeOrder.count({
        where: {
          userId: user,
          status: { in: ["pending", "processing"] },
          expiresAt: { gt: new Date() },
        },
      });
      if (activeIntents >= 5)
        throw new BadRequestException(
          "ابتدا وضعیت پرداخت‌های در انتظار را بررسی کنید",
        );
      const q = await this.catalog.quote(tx, user, input);
      if (
        body.expectedAmountRial != null &&
        integer(body.expectedAmountRial, "مبلغ مورد تأیید") !== q.amountRial
      ) {
        throw new BadRequestException(
          "قیمت تغییر کرده است؛ مبلغ جدید را بررسی و دوباره خرید کنید",
        );
      }
      if (
        body.expectedOriginalAmountRial != null &&
        integer(body.expectedOriginalAmountRial, "قیمت مورد تأیید") !==
          q.originalAmountRial
      ) {
        throw new BadRequestException(
          "قیمت خدمت تغییر کرده است؛ صفحه خرید را به‌روزرسانی کنید",
        );
      }
      const gateway =
        input.paymentMethod === "wallet" || q.amountRial === 0
          ? "WALLET"
          : "ZIBAL";
      if (gateway === "ZIBAL") this.gateway.ready();
      const row = await tx.financeOrder.create({
        data: {
          userId: user,
          requestKey,
          requestHash: hash,
          kind: input.kind,
          sku: input.kind === "COACH_PLAN" ? input.sku || "coach_pro" : null,
          trainerId: q.trainerId,
          serviceType: q.serviceType,
          programId: input.programId,
          gateway,
          status: gateway === "WALLET" ? "pending" : "processing",
          originalAmountRial: q.originalAmountRial,
          amountRial: q.amountRial,
          discountAmountRial: q.discountAmountRial,
          discountCodeId: q.discountCodeId,
          snapshot: q.snapshot,
          expiresAt: addDays(new Date(), 15 / 1440),
        },
      });
      if (gateway === "WALLET") {
        await this.store.walletDelta(
          tx,
          user,
          -row.amountRial,
          row.kind === "COACH_PLAN" ? "AI_PURCHASE" : "PROGRAM_PURCHASE",
          "خرید خدمات",
          row.id,
        );
        return { row: await this.fulfill(tx, row), initiate: false };
      }
      return { row, initiate: true };
    });
    let row = prepared.row;
    if (prepared.initiate) {
      try {
        const trackId = await this.gateway.request(row.id, row.amountRial);
        row = await this.store.transaction(async (tx) =>
          tx.financeOrder.update({
            where: { id: row.id },
            data: { trackId, status: "pending" },
          }),
        );
      } catch {
        await this.store.transaction(async (tx) =>
          tx.financeOrder.updateMany({
            where: { id: row.id, status: "processing", trackId: null },
            data: { status: "failed" },
          }),
        );
        throw new ServiceUnavailableException(
          "درخواست درگاه انجام نشد؛ موجودی کیف پول کسر نشده است",
        );
      }
    }
    this.store.changed(user, ...(row.trainerId ? [row.trainerId] : []));
    return this.receipt(row);
  }
  paymentStartUrl(trackId: string) {
    return typeof this.gateway?.startUrl === "function"
      ? this.gateway.startUrl(trackId)
      : `https://gateway.zibal.ir/start/${trackId}`;
  }
  receipt(row: FinanceOrder) {
    const snapshot = object(row.snapshot);
    const paymentUrl =
      row.trackId &&
      !["completed", "refunded", "cancelled", "failed"].includes(row.status)
        ? this.paymentStartUrl(row.trackId)
        : null;
    return {
      success: ["completed", "pending", "processing"].includes(row.status),
      paid: row.status === "completed",
      kind: row.kind,
      status: row.status,
      transaction_id: row.id,
      session_id: row.id,
      isWalletPayment: row.gateway === "WALLET",
      payment_method: row.gateway === "WALLET" ? "wallet" : "direct",
      requires_payment: !!paymentUrl,
      payment_url: paymentUrl,
      paymentUrl,
      payUrl: paymentUrl,
      trackId: row.trackId,
      track_id: row.trackId,
      amount: row.amountRial,
      original_amount: row.originalAmountRial,
      discount_amount: row.discountAmountRial,
      discount_code: snapshot.discount_code || null,
      refNumber: row.refNumber,
      ref_number: row.refNumber,
      subscription_id: snapshot.subscription_id ?? null,
      plan_id: row.sku,
      plan_title: snapshot.title,
      message:
        row.status === "completed"
          ? "خرید با موفقیت ثبت شد"
          : row.status === "refunded"
            ? "مبلغ پرداخت به کیف پول بازگردانده شد"
            : "وضعیت پرداخت ثبت شد",
    };
  }
  async status(user: string, id: string) {
    return this.receipt(
      await this.store.ownedOrder(this.store.prisma, user, id),
    );
  }
  async verify(user: string, id: string, track?: string) {
    const row = await this.store.ownedOrder(this.store.prisma, user, id);
    if (track && row.trackId !== track)
      throw new BadRequestException("شناسه پرداخت با سفارش مطابقت ندارد");
    if (row.status === "completed" || row.status === "refunded")
      return this.receipt(row);
    if (row.gateway !== "ZIBAL" || !row.trackId)
      throw new BadRequestException("این سفارش هنوز پرداخت قابل تأیید ندارد");
    return this.verifyTrack(row.trackId);
  }
  async verifyTrack(trackId: string) {
    const row = await this.store.prisma.financeOrder.findUnique({
      where: { trackId },
    });
    if (!row) throw new NotFoundException("پرداخت یافت نشد");
    if (row.status === "completed" || row.status === "refunded")
      return this.receipt(row);
    // Callback query strings never prove success. Only the configured merchant's response does.
    let verified = await this.gateway.verify(trackId);
    if (verified.result === 201 && verified.amount == null && typeof this.gateway.inquiry === "function") {
      const inquiry = await this.gateway.inquiry(trackId);
      if (inquiry.result === 100 && inquiry.status === 1) {
        verified = {
          ...verified,
          amount: inquiry.amount,
          refNumber: verified.refNumber ?? inquiry.refNumber,
          orderId: verified.orderId ?? inquiry.orderId,
          status: inquiry.status,
        };
      }
    }
    if (
      ![100, 201].includes(verified.result) ||
      verified.amount !== row.amountRial ||
      (verified.orderId != null && String(verified.orderId) !== row.id)
    ) {
      throw new BadRequestException("پرداخت یا مبلغ آن از درگاه تأیید نشد");
    }
    const saved = await this.store.transaction(async (tx) => {
      const current = await tx.financeOrder.findUniqueOrThrow({
        where: { id: row.id },
      });
      if (["completed", "refunded"].includes(current.status)) return current;
      const receipt = await tx.financeOrder.update({
        where: { id: current.id },
        data: { refNumber: String(verified.refNumber || trackId) },
      });
      const owner = await tx.user.findUniqueOrThrow({
        where: { id: row.userId },
      });
      const refundSettledToWallet = async (reasonText: string) => {
        await this.store.walletDelta(
          tx,
          row.userId,
          row.amountRial,
          "DEPOSIT",
          reasonText,
          row.id,
        );
        await this.store.audit(
          tx,
          row.userId,
          row.userId,
          "late_payment_refund",
          row.id,
          { reason: reasonText },
          `late-refund:${row.id}`,
        );
        return tx.financeOrder.update({
          where: { id: row.id },
          data: { status: "refunded", fulfilledAt: new Date() },
        });
      };
      if (
        ["failed", "cancelled"].includes(current.status) ||
        current.expiresAt < new Date() ||
        !owner.isActive ||
        owner.isBanned
      ) {
        return refundSettledToWallet("بازگشت پرداخت سفارش منقضی یا لغوشده به کیف پول");
      }
      try {
        return await this.fulfill(tx, receipt);
      } catch (err) {
        if (err instanceof BadRequestException || err instanceof NotFoundException) {
          // Bank debit already settled: never strand customer funds on unfulfillable target.
          return refundSettledToWallet("بازگشت خودکار پرداخت تسویه‌شده به‌دلیل عدم امکان تکمیل سفارش");
        }
        throw err;
      }
    });
    this.store.changed(row.userId, ...(row.trainerId ? [row.trainerId] : []));
    return this.receipt(saved);
  }
  private async fulfill(tx: FinanceTx, row: FinanceOrder) {
    if (row.status === "completed") return row;
    const now = new Date();
    const snapshot = object(row.snapshot);
    if (row.kind === "WALLET_TOPUP") {
      await this.store.walletDelta(
        tx,
        row.userId,
        row.amountRial,
        "DEPOSIT",
        "شارژ تأییدشده درگاه",
        row.id,
      );
    } else if (row.kind === "COACH_PLAN") {
      const days = integer(snapshot.validity_days, "مدت اعتبار", 1, 365);
      const existing = await tx.financeSubscription.findUnique({
        where: { userId_planId: { userId: row.userId, planId: row.sku! } },
      });
      const previous = object(existing?.metadata);
      const live = existing?.status === "active" && existing.expiryDate > now;
      const started = live && previous.entitlement_started === true;
      const expiryDate = started
        ? addDays(
            new Date(Math.max(now.getTime(), existing!.expiryDate.getTime())),
            days,
          )
        : addDays(now, 120);
      const data = {
        status: "active",
        priceRial: row.amountRial,
        startDate: started ? existing!.startDate : now,
        expiryDate,
        lastOrderId: row.id,
        metadata: {
          ...(live ? previous : {}),
          plan_id: row.sku,
          entitlement_started: !!started,
          grant_order_ids: [
            ...(live
              ? Array.isArray(previous.grant_order_ids)
                ? previous.grant_order_ids
                : [existing!.lastOrderId]
              : []),
            row.id,
          ],
          validity_days:
            !started && live
              ? integer(previous.validity_days || 0, "مدت") + days
              : days,
          paid_at: now.toISOString(),
        },
      };
      const subscription = await tx.financeSubscription.upsert({
        where: { userId_planId: { userId: row.userId, planId: row.sku! } },
        create: {
          userId: row.userId,
          planId: row.sku!,
          type: "monthly",
          ...data,
        },
        update: { ...data, renewalCount: { increment: 1 } },
      });
      snapshot.subscription_id = subscription.id;
      await tx.featureUsage.upsert({
        where: {
          userId_feature_usageType: {
            userId: row.userId,
            feature: "workout_program_generation",
            usageType: "token_balance",
          },
        },
        create: {
          userId: row.userId,
          feature: "workout_program_generation",
          usageType: "token_balance",
          count: 1,
        },
        update: { count: { increment: 1 } },
      });
      await this.store.audit(
        tx,
        row.userId,
        row.userId,
        "subscription_purchase",
        subscription.id,
        { order_id: row.id, days },
        `subscription:${row.id}`,
      );
    } else {
      const settings = object(snapshot.commission);
      const split = splitAmount(
        row.amountRial,
        Number(settings.commission_percentage),
      );
      const sent = row.kind === "PROGRAM_RENEWAL";
      const editDays = integer(settings.edit_window_days, "مهلت ادیت", 0, 90);
      const holdDays = integer(settings.hold_days, "مهلت نگهداری", 0, 365);
      const purchase = await tx.trainerPurchase.create({
        data: {
          orderId: row.id,
          userId: row.userId,
          trainerId: row.trainerId!,
          serviceType: row.serviceType!,
          originalAmountRial: sent
            ? Number(snapshot.full_price_rial)
            : row.originalAmountRial,
          amountRial: row.amountRial,
          commissionRial: split.commission,
          trainerAmountRial: split.trainer,
          holdDays,
          editWindowDays: editDays,
          expiryDate: addDays(now, 30),
          metadata: { kind: sent ? "program_renewal" : "trainer_service" },
          ...(sent
            ? {
                programId: row.programId,
                status: "active",
                programStatus: "in_progress",
                programSentAt: now,
                editableUntil: addDays(now, editDays),
                releaseAt: addDays(now, editDays + holdDays),
                escrowStatus: "edit_window",
              }
            : {}),
        },
      });
      snapshot.subscription_id = purchase.id;
      await tx.trainerFinanceAccount.upsert({
        where: { userId: row.trainerId! },
        create: { userId: row.trainerId! },
        update: {},
      });
      if (sent) {
        const program = await tx.workoutProgram.findFirst({
          where: {
            id: row.programId!,
            athleteId: row.userId,
            trainerId: row.trainerId,
          },
        });
        if (!program)
          throw new BadRequestException("برنامه دیگر قابل تمدید نیست");
        const priorExpiry = new Date(snapshot.current_expiry);
        const expiry = addDays(
          new Date(
            Math.max(
              Date.now(),
              program.endDate?.getTime() || priorExpiry.getTime(),
            ),
          ),
          33,
        );
        await tx.workoutProgram.update({
          where: { id: program.id },
          data: {
            endDate: expiry,
            isExpired: false,
            clientDocument: {
              ...object(program.clientDocument),
              expiry_date: expiry.toISOString(),
              expires_at: expiry.toISOString(),
              is_expired: false,
            },
          },
        });
      } else {
        const relation = await tx.trainerClientRelation.findUnique({
          where: {
            trainerId_athleteId: {
              trainerId: row.trainerId!,
              athleteId: row.userId,
            },
          },
        });
        await tx.trainerClientRelation.upsert({
          where: {
            trainerId_athleteId: {
              trainerId: row.trainerId!,
              athleteId: row.userId,
            },
          },
          create: {
            trainerId: row.trainerId!,
            athleteId: row.userId,
            status: "PENDING",
          },
          update:
            relation?.status === "ACCEPTED"
              ? {}
              : { status: "PENDING", endDate: null },
        });
      }
      await this.store.notify(
        tx,
        row.trainerId!,
        sent ? "تمدید برنامه شاگرد" : "درخواست خرید خدمت مربی",
        "یک خرید تأییدشده در انتظار رسیدگی شماست",
        { subscription_id: purchase.id, buyer_user_id: row.userId },
      );
    }
    if (row.discountCodeId)
      await tx.financeDiscount.update({
        where: { id: row.discountCodeId },
        data: { usedCount: { increment: 1 } },
      });
    await this.store.notify(
      tx,
      row.userId,
      "پرداخت موفق",
      String(snapshot.title || "خرید خدمات"),
      { transaction_id: row.id },
    );
    await this.store.audit(
      tx,
      row.userId,
      row.userId,
      "order_completed",
      row.id,
      { amount_rial: row.amountRial },
      `fulfill:${row.id}`,
    );
    return tx.financeOrder.update({
      where: { id: row.id },
      data: { status: "completed", fulfilledAt: now, snapshot },
    });
  }
  async cancel(user: string, id: string) {
    const saved = await this.store.transaction(async (tx) => {
      await this.store.user(tx, user);
      const row = await this.store.ownedOrder(tx, user, id);
      if (row.status === "cancelled") return row;
      if (["completed", "refunded", "processing"].includes(row.status))
        throw new BadRequestException("این تراکنش قابل لغو نیست");
      await this.store.audit(tx, user, row.userId, "order_cancelled", id);
      return tx.financeOrder.update({
        where: { id },
        data: { status: "cancelled" },
      });
    });
    return this.receipt(saved);
  }
  async startEntitlement(user: string, body: any) {
    const programId = text(body.programId, "برنامه", 100);
    return this.store.transaction(async (tx) => {
      await this.store.user(tx, user);
      const sub = await tx.financeSubscription.findUnique({
        where: { userId_planId: { userId: user, planId: "coach_pro" } },
      });
      if (!sub || sub.status !== "active" || sub.expiryDate <= new Date())
        throw new ForbiddenException("اشتراک معتبر لازم است");
      if (object(sub.metadata).entitlement_started === true) return sub;
      const program = await tx.workoutProgram.findFirst({
        where: { id: programId, athleteId: user, trainerId: null },
      });
      if (
        !program ||
        program.sourceKey ||
        program.createdAt < sub.startDate ||
        object(program.clientDocument).is_deleted === true
      )
        throw new BadRequestException("برنامه تحویل‌شده معتبر نیست");
      const now = new Date();
      const metadata: Record<string, any> = {
        ...object(sub.metadata),
        entitlement_started: true,
        program_delivered_at: now.toISOString(),
        delivered_program_id: programId,
      };
      await this.store.audit(
        tx,
        user,
        user,
        "subscription_started",
        sub.id,
        { program_id: programId },
        `start:${sub.id}:${sub.lastOrderId}`,
      );
      return tx.financeSubscription.update({
        where: { id: sub.id },
        data: {
          startDate: now,
          expiryDate: addDays(
            now,
            integer(metadata.validity_days, "مدت", 1, 3650),
          ),
          metadata,
        },
      });
    });
  }
  async subscriptionAction(actor: string, id: string, body: any) {
    return this.store.transaction(async (tx) => {
      const row = await tx.financeSubscription.findUnique({ where: { id } });
      if (!row) throw new NotFoundException();
      if (body.action === "cancel" && row.userId === actor) {
        // User cancellation stops future access. It never issues a self-service refund.
        await this.store.audit(tx, actor, actor, "subscription_cancelled", id, {
          reason: text(body.reason || "لغو توسط کاربر", "علت", 1000),
        });
        return tx.financeSubscription.update({
          where: { id },
          data: { status: "cancelled" },
        });
      }
      await this.store.admin(actor, tx);
      if (body.action === "extend") {
        const days = integer(body.days, "روز", 1, 365);
        await this.store.audit(
          tx,
          actor,
          row.userId,
          "subscription_extended",
          id,
          { days, reason: text(body.reason, "علت", 1000) },
        );
        return tx.financeSubscription.update({
          where: { id },
          data: {
            status: "active",
            expiryDate: addDays(
              new Date(Math.max(Date.now(), row.expiryDate.getTime())),
              days,
            ),
          },
        });
      }
      if (body.action !== "cancel") throw new BadRequestException();
      await this.store.audit(
        tx,
        actor,
        row.userId,
        "subscription_cancelled",
        id,
        { reason: text(body.reason, "علت", 1000) },
      );
      return tx.financeSubscription.update({
        where: { id },
        data: { status: "cancelled" },
      });
    });
  }
  async deliver(user: string, id: string, body: any) {
    const saved = await this.store.transaction(async (tx) => {
      const row = await tx.trainerPurchase.findUnique({
        where: { id },
        include: { order: true },
      });
      if (!row || row.trainerId !== user) throw new NotFoundException();
      await this.store.user(tx, user);
      if (
        row.order.status !== "completed" ||
        !["paid", "active"].includes(row.status)
      )
        throw new BadRequestException("خرید معتبر نیست");
      const programId = text(body.programId, "برنامه", 100);
      if (row.programSentAt) {
        if (
          row.programId !== programId &&
          !Object.values(object(object(row.metadata).deliveries)).includes(
            programId,
          )
        )
          throw new BadRequestException(
            "برای این خرید قبلاً برنامه ثبت شده است",
          );
        return row;
      }
      if (row.serviceType === "consulting")
        throw new BadRequestException(
          "مشاوره به تأیید استفاده توسط شاگرد نیاز دارد",
        );
      const part =
        body.programKind === "food" || row.serviceType === "diet"
          ? "diet"
          : "training";
      if (row.serviceType !== "package" && row.serviceType !== part)
        throw new BadRequestException("نوع برنامه با خرید مطابقت ندارد");
      const model = part === "diet" ? tx.mealPlan : tx.workoutProgram;
      const program = await (model as any).findFirst({
        where: { id: programId, trainerId: user, athleteId: row.userId },
      });
      const doc = object(program?.clientDocument);
      if (
        !program ||
        !doc.sent_at ||
        doc.is_deleted === true ||
        program.createdAt < row.createdAt
      )
        throw new BadRequestException(
          "برنامه ارسال‌شده برای این خرید یافت نشد",
        );
      const metadata = object(row.metadata);
      const deliveries = { ...object(metadata.deliveries), [part]: programId };
      if (
        row.serviceType === "package" &&
        (!deliveries.training || !deliveries.diet)
      ) {
        return tx.trainerPurchase.update({
          where: { id },
          data: {
            metadata: { ...metadata, deliveries },
            programStatus: "in_progress",
          },
        });
      }
      if (row.serviceType === "package") {
        // Both components must still be valid when the package is completed.
        const components = await Promise.all([
          tx.workoutProgram.findFirst({
            where: {
              id: deliveries.training,
              trainerId: user,
              athleteId: row.userId,
            },
          }),
          tx.mealPlan.findFirst({
            where: {
              id: deliveries.diet,
              trainerId: user,
              athleteId: row.userId,
            },
          }),
        ]);
        if (
          components.some(
            (p) =>
              !p ||
              !object(p.clientDocument).sent_at ||
              object(p.clientDocument).is_deleted === true ||
              p.createdAt < row.createdAt,
          )
        ) {
          throw new BadRequestException(
            "هر دو بخش بسته باید ارسال‌شده و معتبر باشند",
          );
        }
      }
      const now = new Date();
      await this.store.audit(
        tx,
        user,
        row.userId,
        "program_delivered",
        row.id,
        { program_id: programId },
        `deliver:${id}`,
      );
      return tx.trainerPurchase.update({
        where: { id },
        data: {
          programId,
          status: "active",
          programStatus: "in_progress",
          programSentAt: now,
          editableUntil: addDays(now, row.editWindowDays),
          releaseAt: addDays(now, row.editWindowDays + row.holdDays),
          escrowStatus:
            row.escrowStatus === "frozen" ? "frozen" : "edit_window",
          expiryDate: addDays(now, 33),
          metadata: { ...metadata, deliveries },
        },
      });
    });
    this.store.changed(saved.userId, saved.trainerId);
    return saved;
  }
  async purchaseAction(actor: string, id: string, body: any) {
    if (body.action === "cancel")
      return this.cancelPurchase(actor, id, body.reason);
    return this.store.transaction(async (tx) => {
      await this.store.user(tx, actor);
      const row = await tx.trainerPurchase.findUnique({
        where: { id },
        include: { order: true },
      });
      if (!row) throw new NotFoundException();
      const owns = actor === row.userId;
      const trainer = actor === row.trainerId;
      if (!owns && !trainer) throw new NotFoundException();
      if (
        row.order.status !== "completed" ||
        !["paid", "active"].includes(row.status)
      )
        throw new BadRequestException("خرید معتبر نیست");
      if (body.action === "first_usage" && owns) {
        if (row.serviceType === "consulting" && !row.programSentAt) {
          const now = new Date();
          await this.store.audit(
            tx,
            actor,
            actor,
            "consultation_confirmed",
            id,
          );
          return tx.trainerPurchase.update({
            where: { id },
            data: {
              firstUsageAt: now,
              programSentAt: now,
              status: "active",
              programStatus: "completed",
              editableUntil: addDays(now, row.editWindowDays),
              releaseAt: addDays(now, row.editWindowDays + row.holdDays),
              escrowStatus:
                row.escrowStatus === "frozen" ? "frozen" : "edit_window",
            },
          });
        }
        if (!row.programSentAt || row.status !== "active")
          throw new BadRequestException("برنامه آماده استفاده نیست");
        return tx.trainerPurchase.update({
          where: { id },
          data: { firstUsageAt: row.firstUsageAt || new Date() },
        });
      }
      if (body.action === "accept" && trainer) {
        const relation = await tx.trainerClientRelation.findUnique({
          where: {
            trainerId_athleteId: { trainerId: actor, athleteId: row.userId },
          },
        });
        if (
          relation?.status !== "ACCEPTED" ||
          !["paid", "active"].includes(row.status)
        )
          throw new BadRequestException("رابطه مربی و شاگرد تأیید نشده است");
        return tx.trainerPurchase.update({
          where: { id },
          data: { status: "active" },
        });
      }
      if (body.action === "complete" && row.programSentAt)
        return tx.trainerPurchase.update({
          where: { id },
          data: { programStatus: "completed" },
        });
      // Paid service cancellation and expiry dates cannot be authored by either party.
      throw new ForbiddenException(
        "تغییر مالی این خرید فقط از مسیر پرداخت یا بازپرداخت مجاز است",
      );
    });
  }
  private async cancelPurchase(actor: string, id: string, reason: string) {
    const saved = await this.store.transaction(async (tx) => {
      await this.store.user(tx, actor);
      const row = await tx.trainerPurchase.findUnique({
        where: { id },
        include: { order: true },
      });
      if (!row || ![row.userId, row.trainerId].includes(actor))
        throw new NotFoundException();
      if (row.order.status === "refunded") return row;
      const relation = await tx.trainerClientRelation.findUnique({
        where: {
          trainerId_athleteId: {
            trainerId: row.trainerId,
            athleteId: row.userId,
          },
        },
      });
      const deliveries = object(object(row.metadata).deliveries);
      const hasPartialDelivery = Object.keys(deliveries).length > 0;
      const escrowBlocked =
        row.releasedAt != null ||
        ["frozen", "withdrawable", "refunded"].includes(row.escrowStatus);
      const relationWasAccepted =
        relation?.status === "ACCEPTED" || relation?.startDate != null;
      if (
        row.order.status !== "completed" ||
        row.programSentAt ||
        hasPartialDelivery ||
        escrowBlocked ||
        (actor === row.userId && (row.status === "active" || relationWasAccepted))
      ) {
        throw new BadRequestException(
          "پس از پذیرش، تحویل، آزادسازی یا مسدودی امانت، بازپرداخت نیاز به بررسی مدیر دارد",
        );
      }
      const why = text(reason || "لغو درخواست پیش از تحویل", "علت", 1000);
      await this.store.walletDelta(
        tx,
        row.userId,
        row.amountRial,
        "DEPOSIT",
        "بازپرداخت درخواست لغوشده مربی به کیف پول",
        row.orderId,
      );
      await tx.financeOrder.update({
        where: { id: row.orderId },
        data: { status: "refunded" },
      });
      await this.store.audit(
        tx,
        actor,
        row.userId,
        "order_refunded",
        row.orderId,
        { reason: why, destination: "wallet", amount_rial: row.amountRial },
        `refund:${row.orderId}`,
      );
      await this.store.notify(
        tx,
        row.userId,
        "درخواست مربی لغو شد",
        "مبلغ خرید به کیف پول شما بازگردانده شد",
        { transaction_id: row.orderId },
      );
      return tx.trainerPurchase.update({
        where: { id },
        data: { status: "cancelled", escrowStatus: "refunded" },
      });
    });
    this.store.changed(saved.userId, saved.trainerId);
    return saved;
  }
  private async releaseMatured(tx: FinanceTx, trainer: string) {
    await tx.trainerPurchase.updateMany({
      where: {
        trainerId: trainer,
        escrowStatus: "edit_window",
        editableUntil: { lte: new Date() },
        releaseAt: { gt: new Date() },
        order: { status: "completed" },
      },
      data: { escrowStatus: "hold" },
    });
    const rows = await tx.trainerPurchase.findMany({
      where: {
        trainerId: trainer,
        releasedAt: null,
        releaseAt: { lte: new Date() },
        escrowStatus: { in: ["edit_window", "hold"] },
        order: { status: "completed" },
      },
    });
    if (!rows.length) return;
    const amount = rows.reduce((sum, row) => sum + row.trainerAmountRial, 0);
    const account = await tx.trainerFinanceAccount.upsert({
      where: { userId: trainer },
      create: { userId: trainer },
      update: {},
    });
    const beforeBalance = Number(account.balanceRial);
    const nextBalance = beforeBalance + amount;
    if (!Number.isSafeInteger(nextBalance) || nextBalance < 0) {
      throw new BadRequestException("سقف عددی موجودی حساب مربی پر شده است؛ لطفاً ابتدا تسویه انجام دهید");
    }
    await tx.trainerFinanceAccount.update({
      where: { userId: trainer },
      data: { balanceRial: { increment: BigInt(amount) } },
    });
    if ((tx as any).trainerLedgerEntry?.create) {
      await (tx as any).trainerLedgerEntry.create({
        data: {
          trainerId: trainer,
          type: "ESCROW_RELEASE",
          amountRial: BigInt(amount),
          balanceBeforeRial: BigInt(beforeBalance),
          balanceAfterRial: BigInt(nextBalance),
          reference: rows.map((r) => r.id).join(",").slice(0, 200),
          metadata: { purchaseIds: rows.map((r) => r.id) },
        },
      });
    }
    for (const row of rows) {
      await tx.trainerPurchase.update({
        where: { id: row.id },
        data: { escrowStatus: "withdrawable", releasedAt: new Date() },
      });
      await this.store.audit(
        tx,
        trainer,
        trainer,
        "escrow_released",
        row.id,
        { amount_rial: row.trainerAmountRial },
        `release:${row.id}`,
      );
    }
  }
  async refreshEscrow(actor: string, subscriptionId?: string) {
    const user = await this.store.user(this.store.prisma, actor);
    let trainers = [actor];
    if (subscriptionId) {
      const row = await this.store.prisma.trainerPurchase.findUnique({
        where: { id: subscriptionId },
      });
      if (
        !row ||
        (user.role !== "ADMIN" &&
          row.userId !== actor &&
          row.trainerId !== actor)
      )
        throw new NotFoundException();
      trainers = [row.trainerId];
    } else if (user.role === "ADMIN") {
      trainers = (await this.store.prisma.trainerFinanceAccount.findMany({ select: { userId: true } })).map(
        (r) => r.userId,
      );
    }
    const failedTrainers: string[] = [];
    for (const trainer of trainers) {
      try {
        await this.store.transaction(async (tx) => {
          await this.releaseMatured(tx, trainer);
        }, `trainer-escrow:${trainer}`);
      } catch {
        failedTrainers.push(trainer);
      }
    }
    return { success: failedTrainers.length === 0, failedTrainers };
  }
  async earnings(actor: string, trainer: string) {
    await this.store.visible(actor, trainer);
    return this.store.transaction(async (tx) => {
      await this.releaseMatured(tx, trainer);
      const [account, rows] = await Promise.all([
        tx.trainerFinanceAccount.findUnique({ where: { userId: trainer } }),
        tx.trainerPurchase.findMany({
          where: { trainerId: trainer, order: { status: "completed" } },
          include: { user: { include: { profile: true } } },
          orderBy: [{ releasedAt: "desc" }, { createdAt: "desc" }],
        }),
      ]);
      const now = new Date();
      const sums = {
        in_platform: 0,
        edit_window: 0,
        hold: 0,
        frozen: 0,
        withdrawable: 0,
      };
      for (const r of rows) {
        if (r.releasedAt) continue;
        const key =
          r.escrowStatus === "frozen"
            ? "frozen"
            : !r.programSentAt
              ? "in_platform"
              : r.editableUntil && r.editableUntil > now
                ? "edit_window"
                : "hold";
        sums[key] += r.trainerAmountRial;
      }
      const accountBalance = Number(account?.balanceRial || 0);
      const accountReserved = Number(account?.reservedRial || 0);
      sums.withdrawable =
        account && !account.isFrozen
          ? accountBalance - accountReserved
          : 0;
      let available = sums.withdrawable;
      const allEarnings = rows.map((r) => {
        const unspent = r.releasedAt
          ? Math.min(available, r.trainerAmountRial)
          : 0;
        available -= unspent;
        const status = r.releasedAt
          ? account?.isFrozen
            ? "frozen"
            : unspent > 0
              ? "withdrawable"
              : "settled"
          : r.escrowStatus === "frozen"
            ? "frozen"
            : !r.programSentAt
              ? "in_platform"
              : r.editableUntil && r.editableUntil > now
                ? "edit_window"
                : "hold";
        const labels = {
          withdrawable: "قابل برداشت",
          settled: "تسویه، انتقال یا رزروشده",
          frozen: "مسدود",
          in_platform: "در انتظار برنامه",
          edit_window: "مهلت ویرایش",
          hold: "در حال نگهداری",
        };
        return {
          id: r.id,
          amount: r.trainerAmountRial,
          available_amount: unspent,
          original_amount: r.trainerAmountRial,
          service_type: r.serviceType,
          status,
          status_label: labels[status],
          is_available: unspent > 0,
          is_frozen: status === "frozen",
          is_visible: ["hold", "withdrawable", "frozen", "settled"].includes(
            status,
          ),
          is_pending_program: status === "in_platform",
          is_edit_window: status === "edit_window",
          hold_until: r.releaseAt?.toISOString(),
          hold_start: r.editableUntil?.toISOString(),
          edit_until: r.editableUntil?.toISOString(),
          created_at: r.createdAt.toISOString(),
          buyer: {
            id: r.userId,
            first_name: r.user.profile?.firstName,
            last_name: r.user.profile?.lastName,
            username: r.user.username,
            avatar_url: r.user.profile?.avatarUrl,
          },
        };
      });
      const settings = await this.catalog.commission(tx);
      return {
        ...sums,
        pending: sums.hold,
        total_earnings: rows.reduce((n, r) => n + r.trainerAmountRial, 0),
        reserved: accountReserved,
        onHold: sums.hold + sums.frozen,
        total: sums.hold + sums.frozen + accountBalance,
        pendingProgram: sums.in_platform,
        pendingProgramCount: allEarnings.filter((r) => r.is_pending_program)
          .length,
        inEditWindow: sums.edit_window,
        inEditWindowCount: allEarnings.filter((r) => r.is_edit_window).length,
        pendingPayouts: accountReserved,
        holdDays: settings.hold_days,
        editWindowDays: settings.edit_window_days,
        commissionPercentage: settings.commission_percentage,
        visibleEarnings: allEarnings.filter((r) => r.is_visible),
        allEarnings,
        available_balance: sums.withdrawable,
        payout_blocked: account?.isFrozen || false,
        payout_block_reason: account?.freezeReason || null,
      };
    });
  }
  async escrowAction(actor: string, id: string, body: any) {
    const saved = await this.store.transaction(async (tx) => {
      await this.store.admin(actor, tx);
      const row = await tx.trainerPurchase.findUnique({
        where: { id },
        include: { order: true },
      });
      if (!row || row.order.status !== "completed")
        throw new NotFoundException();
      const reason = text(body.reason, "علت", 1000);
      if (row.releasedAt)
        throw new BadRequestException(
          "درآمد آزادشده را از مسدودسازی کلی برداشت مربی کنترل کنید",
        );
      if (!["freeze", "unfreeze", "release"].includes(body.action))
        throw new BadRequestException();
      await this.store.audit(
        tx,
        actor,
        row.trainerId,
        `escrow_${body.action}`,
        id,
        { reason },
      );
      const now = new Date();
      const result = await tx.trainerPurchase.update({
        where: { id },
        data:
          body.action === "freeze"
            ? { escrowStatus: "frozen", frozenReason: reason }
            : body.action === "release"
              ? {
                  escrowStatus: "hold",
                  releaseAt: now,
                  programSentAt: row.programSentAt ?? now,
                  status: "active",
                  frozenReason: null,
                }
              : {
                  escrowStatus: row.programSentAt ? "hold" : "in_platform",
                  frozenReason: null,
                },
      });
      await this.releaseMatured(tx, row.trainerId);
      return result;
    });
    this.store.changed(saved.trainerId);
    return { success: true };
  }
  async blockPayout(actor: string, trainerId: string, body: any) {
    await this.store.admin(actor);
    const frozen = body.blocked;
    if (typeof frozen !== "boolean") throw new BadRequestException();
    await this.store.transaction(async (tx) => {
      await this.store.admin(actor, tx);
      const trainer = await this.store.user(tx, trainerId);
      if (trainer.role !== "TRAINER") throw new BadRequestException();
      const reason = text(body.reason, "علت", 1000);
      await tx.trainerFinanceAccount.upsert({
        where: { userId: trainerId },
        create: {
          userId: trainerId,
          isFrozen: frozen,
          freezeReason: frozen ? reason : null,
        },
        update: { isFrozen: frozen, freezeReason: frozen ? reason : null },
      });
      await this.store.audit(
        tx,
        actor,
        trainerId,
        frozen ? "payout_blocked" : "payout_unblocked",
        trainerId,
        { reason },
      );
    });
    return { success: true };
  }
  async createPayout(user: string, body: any) {
    const requestKey = text(body.requestKey, "شناسه درخواست", 120, 8);
    const amount = integer(body.amount, "مبلغ برداشت", 100000, 100_000_000);
    const cardNumber = text(body.card_number, "کارت", 24).replace(/\s/g, "");
    if (!/^\d{16}$/.test(cardNumber))
      throw new BadRequestException("شماره کارت باید ۱۶ رقم باشد");
    const name = text(body.card_owner_name, "صاحب حساب", 120);
    const row = await this.store.transaction(async (tx) => {
      const trainer = await this.store.user(tx, user);
      if (trainer.role !== "TRAINER") throw new ForbiddenException();
      const existing = await tx.financePayout.findUnique({
        where: { trainerId_requestKey: { trainerId: user, requestKey } },
      });
      if (existing) {
        if (
          existing.amountRial !== amount ||
          existing.cardNumber !== cardNumber ||
          existing.cardOwnerName !== name
        )
          throw new BadRequestException("شناسه درخواست تکراری با داده متفاوت");
        return existing;
      }
      await this.releaseMatured(tx, user);
      const account = await tx.trainerFinanceAccount.findUnique({
        where: { userId: user },
      });
      if (
        !account ||
        account.isFrozen ||
        Number(account.balanceRial) - Number(account.reservedRial) < amount
      )
        throw new BadRequestException(
          "درآمد قابل برداشت کافی نیست یا برداشت مسدود است",
        );
      await tx.trainerFinanceAccount.update({
        where: { userId: user },
        data: { reservedRial: { increment: BigInt(amount) } },
      });
      const payout = await tx.financePayout.create({
        data: {
          trainerId: user,
          requestKey,
          amountRial: amount,
          finalRial: amount,
          cardNumber,
          cardOwnerName: name,
          bankName: body.bank_name ? text(body.bank_name, "بانک", 100) : null,
        },
      });
      await this.store.audit(tx, user, user, "payout_requested", payout.id, {
        amount_rial: amount,
      });
      return payout;
    });
    this.store.changed(user);
    return {
      success: true,
      request_id: row.id,
      message: "درخواست برداشت ثبت شد",
    };
  }
  async payoutAction(actor: string, id: string, body: any) {
    const row = await this.store.transaction(async (tx) => {
      await this.store.admin(actor, tx);
      const payout = await tx.financePayout.findUnique({ where: { id } });
      if (!payout) throw new NotFoundException();
      if (
        (body.action === "approve" && payout.status === "approved") ||
        (body.action === "reject" && payout.status === "rejected")
      )
        return payout;
      if (body.action === "complete" && payout.status === "completed") {
        if (body.reference && payout.reference !== body.reference)
          throw new BadRequestException("شماره تسویه متفاوت است");
        return payout;
      }
      if (body.action === "approve" && payout.status === "pending") {
        const penalty = integer(
          body.penalty_amount || 0,
          "کسورات",
          0,
          payout.amountRial,
        );
        const reason = penalty
          ? text(body.penalty_reason, "علت کسورات", 1000)
          : null;
        const result = await tx.financePayout.update({
          where: { id },
          data: {
            status: "approved",
            penaltyRial: penalty,
            penaltyReason: reason,
            finalRial: payout.amountRial - penalty,
            adminNotes: body.admin_notes
              ? text(body.admin_notes, "یادداشت", 2000)
              : null,
            reviewedBy: actor,
            reviewedAt: new Date(),
          },
        });
        await this.store.audit(
          tx,
          actor,
          payout.trainerId,
          "payout_approved",
          id,
          { penalty_amount: penalty, reason },
        );
        return result;
      }
      if (
        body.action === "reject" &&
        ["pending", "approved"].includes(payout.status)
      ) {
        const reason = text(body.reason, "علت", 1000);
        await tx.trainerFinanceAccount.update({
          where: { userId: payout.trainerId },
          data: { reservedRial: { decrement: BigInt(payout.amountRial) } },
        });
        await this.store.audit(
          tx,
          actor,
          payout.trainerId,
          "payout_rejected",
          id,
          { reason },
        );
        return tx.financePayout.update({
          where: { id },
          data: {
            status: "rejected",
            adminNotes: reason,
            reviewedBy: actor,
            reviewedAt: new Date(),
          },
        });
      }
      if (body.action === "complete" && payout.status === "approved") {
        const reference = text(
          body.reference,
          "شماره پیگیری تسویه بانکی",
          100,
          4,
        );
        const account = await tx.trainerFinanceAccount.findUniqueOrThrow({
          where: { userId: payout.trainerId },
        });
        if (account.isFrozen)
          throw new BadRequestException("برداشت مربی مسدود است");
        if (await tx.financePayout.findUnique({ where: { reference } }))
          throw new BadRequestException("شماره پیگیری قبلاً ثبت شده است");
        const beforeBal = Number(account.balanceRial);
        await tx.trainerFinanceAccount.update({
          where: { userId: payout.trainerId },
          data: {
            balanceRial: { decrement: BigInt(payout.amountRial) },
            reservedRial: { decrement: BigInt(payout.amountRial) },
          },
        });
        if ((tx as any).trainerLedgerEntry?.create) {
          await (tx as any).trainerLedgerEntry.create({
            data: {
              trainerId: payout.trainerId,
              type: "PAYOUT_COMPLETE",
              amountRial: BigInt(-payout.amountRial),
              balanceBeforeRial: BigInt(beforeBal),
              balanceAfterRial: BigInt(beforeBal - payout.amountRial),
              reference,
              metadata: { payoutId: id, penaltyRial: payout.penaltyRial },
            },
          });
        }
        await this.store.audit(
          tx,
          actor,
          payout.trainerId,
          "payout_completed",
          id,
          {
            amount_rial: payout.finalRial,
            penalty_amount: payout.penaltyRial,
            reference,
          },
        );
        return tx.financePayout.update({
          where: { id },
          data: { status: "completed", completedAt: new Date(), reference },
        });
      }
      throw new BadRequestException("گذار وضعیت برداشت مجاز نیست");
    });
    this.store.changed(row.trainerId);
    return {
      success: true,
      message:
        row.status === "completed"
          ? "تسویه بانکی دستی ثبت شد"
          : "وضعیت درخواست به‌روزرسانی شد",
    };
  }
  async transferEarnings(user: string, body: any) {
    const amount = integer(body.amount, "مبلغ", 1);
    const key = text(body.requestKey, "شناسه درخواست", 120, 8);
    return this.store.transaction(async (tx) => {
      await this.store.user(tx, user);
      const dedupeKey = `transfer:${user}:${key}`;
      const prior = await tx.financeAudit.findUnique({ where: { dedupeKey } });
      if (prior) {
        if (object(prior.data).amount_rial !== amount)
          throw new BadRequestException("شناسه درخواست متفاوت است");
        return { success: true };
      }
      await this.releaseMatured(tx, user);
      const account = await tx.trainerFinanceAccount.findUnique({
        where: { userId: user },
      });
      if (
        !account ||
        account.isFrozen ||
        Number(account.balanceRial) - Number(account.reservedRial) < amount
      )
        throw new BadRequestException("درآمد آزاد کافی نیست");
      const beforeTransferBal = Number(account.balanceRial);
      await tx.trainerFinanceAccount.update({
        where: { userId: user },
        data: { balanceRial: { decrement: BigInt(amount) } },
      });
      if ((tx as any).trainerLedgerEntry?.create) {
        await (tx as any).trainerLedgerEntry.create({
          data: {
            trainerId: user,
            type: "WALLET_TRANSFER",
            amountRial: BigInt(-amount),
            balanceBeforeRial: BigInt(beforeTransferBal),
            balanceAfterRial: BigInt(beforeTransferBal - amount),
            reference: key,
          },
        });
      }
      await this.store.walletDelta(
        tx,
        user,
        amount,
        "DEPOSIT",
        "انتقال درآمد مربی به کیف پول",
        key,
      );
      await this.store.audit(
        tx,
        user,
        user,
        "earnings_transfer",
        key,
        { amount_rial: amount },
        dedupeKey,
      );
      return { success: true, message: "درآمد به کیف پول منتقل شد" };
    });
  }
  async refund(actor: string, id: string, reason: string) {
    const row = await this.store.transaction(async (tx) => {
      await this.store.admin(actor, tx);
      const order = await tx.financeOrder.findUnique({
        where: { id },
        include: { purchase: true },
      });
      if (!order) throw new NotFoundException();
      if (order.status === "refunded") return order;
      if (order.status !== "completed" || order.kind === "WALLET_TOPUP")
        throw new BadRequestException("این خرید قابل بازپرداخت نیست");
      const why = text(reason, "علت بازپرداخت", 1000);
      if (order.purchase) {
        const p = order.purchase;
        if (p.releasedAt && p.trainerAmountRial) {
          const account = await tx.trainerFinanceAccount.findUniqueOrThrow({
            where: { userId: p.trainerId },
          });
          if (Number(account.balanceRial) - Number(account.reservedRial) < p.trainerAmountRial)
            throw new BadRequestException(
              "درآمد این خرید برداشت شده است؛ تطبیق مالی دستی لازم است",
            );
          const beforeRefundBal = Number(account.balanceRial);
          await tx.trainerFinanceAccount.update({
            where: { userId: p.trainerId },
            data: { balanceRial: { decrement: BigInt(p.trainerAmountRial) } },
          });
          if ((tx as any).trainerLedgerEntry?.create) {
            await (tx as any).trainerLedgerEntry.create({
              data: {
                trainerId: p.trainerId,
                type: "ADMIN_REFUND",
                amountRial: BigInt(-p.trainerAmountRial),
                balanceBeforeRial: BigInt(beforeRefundBal),
                balanceAfterRial: BigInt(beforeRefundBal - p.trainerAmountRial),
                reference: order.id,
                metadata: { purchaseId: p.id, reason: why },
              },
            });
          }
        }
        await tx.trainerPurchase.update({
          where: { id: p.id },
          data: { status: "cancelled", escrowStatus: "refunded" },
        });
        if (order.kind === "PROGRAM_RENEWAL" && order.programId) {
          const program = await tx.workoutProgram.findFirst({
            where: {
              id: order.programId,
              athleteId: order.userId,
              trainerId: order.trainerId,
            },
          });
          if (program?.endDate) {
            const expiry = addDays(program.endDate, -33);
            const expired = expiry <= new Date();
            await tx.workoutProgram.update({
              where: { id: program.id },
              data: {
                endDate: expiry,
                isExpired: expired,
                clientDocument: {
                  ...object(program.clientDocument),
                  expiry_date: expiry.toISOString(),
                  expires_at: expiry.toISOString(),
                  is_expired: expired,
                },
              },
            });
          }
        }
      }
      if (order.kind === "COACH_PLAN") {
        const sub = await tx.financeSubscription.findUnique({
          where: {
            userId_planId: { userId: order.userId, planId: order.sku! },
          },
        });
        if (sub) {
          const metadata = object(sub.metadata);
          const grants = Array.isArray(metadata.grant_order_ids)
            ? metadata.grant_order_ids
            : [sub.lastOrderId];
          const days = Number(object(order.snapshot).validity_days);
          if (grants.includes(order.id)) {
            const remaining = Math.max(
              0,
              Number(metadata.validity_days || 0) - days,
            );
            const expiry = metadata.entitlement_started
              ? addDays(sub.expiryDate, -days)
              : sub.expiryDate;
            await tx.financeSubscription.update({
              where: { id: sub.id },
              data: {
                expiryDate: expiry,
                status: metadata.entitlement_started
                  ? expiry > new Date()
                    ? "active"
                    : "cancelled"
                  : remaining
                    ? "active"
                    : "cancelled",
                metadata: {
                  ...metadata,
                  grant_order_ids: grants.filter(
                    (id: string) => id !== order.id,
                  ),
                  validity_days: remaining,
                },
              },
            });
          }
          await tx.featureUsage.updateMany({
            where: {
              userId: order.userId,
              feature: "workout_program_generation",
              usageType: "token_balance",
              count: { gt: 0 },
            },
            data: { count: { decrement: 1 } },
          });
        }
      }
      await this.store.walletDelta(
        tx,
        order.userId,
        order.amountRial,
        "DEPOSIT",
        "بازپرداخت خرید به کیف پول",
        id,
      );
      await this.store.audit(
        tx,
        actor,
        order.userId,
        "order_refunded",
        id,
        { reason: why, destination: "wallet", amount_rial: order.amountRial },
        `refund:${id}`,
      );
      await this.store.notify(
        tx,
        order.userId,
        "بازپرداخت به کیف پول",
        "مبلغ خرید به کیف پول شما بازگردانده شد",
        { transaction_id: id },
      );
      return tx.financeOrder.update({
        where: { id },
        data: { status: "refunded" },
      });
    });
    this.store.changed(row.userId, ...(row.trainerId ? [row.trainerId] : []));
    return { success: true, destination: "wallet", transaction_id: id };
  }
  async consumeFeature(user: string, body: any) {
    const feature = text(body.feature, "ویژگی", 80);
    const key = text(body.requestKey, "شناسه درخواست", 120, 8);
    if (!["progress_analysis", "workout_program_generation"].includes(feature))
      throw new BadRequestException();
    return this.store.transaction(async (tx) => {
      await this.store.user(tx, user);
      const dedupeKey = `usage:${user}:${feature}:${key}`;
      if (await tx.financeAudit.findUnique({ where: { dedupeKey } }))
        return { success: true };
      const sub = await tx.financeSubscription.findFirst({
        where: {
          userId: user,
          status: "active",
          expiryDate: { gt: new Date() },
        },
      });
      const unlimited =
        sub &&
        (feature === "workout_program_generation" ||
          object(sub.metadata).entitlement_started === true);
      if (!unlimited) {
        if (feature !== "progress_analysis")
          throw new ForbiddenException("خرید برنامه مربی هوشمند لازم است");
        const count = await tx.featureUsage.upsert({
          where: {
            userId_feature_usageType: {
              userId: user,
              feature,
              usageType: "total",
            },
          },
          create: { userId: user, feature, usageType: "total", count: 0 },
          update: {},
        });
        if (count.count >= 3)
          throw new ForbiddenException("سهمیه رایگان تحلیل تمام شده است");
        await tx.featureUsage.update({
          where: { id: count.id },
          data: { count: { increment: 1 } },
        });
      }
      await this.store.audit(
        tx,
        user,
        user,
        "feature_used",
        feature,
        { unlimited: !!unlimited },
        dedupeKey,
      );
      return { success: true };
    }, `ai:${user}`);
  }
  async requireAiAccess(user: string, allowPendingProgram = false) {
    await this.store.user(this.store.prisma, user);
    const subscription = await this.store.prisma.financeSubscription.findFirst({
      where: { userId: user, status: "active", expiryDate: { gt: new Date() } },
    });
    const started = object(subscription?.metadata).entitlement_started === true;
    if (!subscription || (!started && !allowPendingProgram))
      throw new ForbiddenException(
        "برای استفاده از سرویس ابری مربی، خرید و فعال‌سازی برنامه معتبر لازم است",
      );
    return subscription;
  }
  async authorizeWorkoutGeneration(user: string, requestKey?: unknown) {
    return this.store.transaction(async (tx) => {
      await this.store.user(tx, user);
      const sub = await tx.financeSubscription.findFirst({
        where: { userId: user, status: "active", expiryDate: { gt: new Date() } },
      });
      if (!sub) {
        throw new ForbiddenException("برای ساخت برنامه اختصاصی، خرید بسته مربی هوشمند لازم است");
      }
      const dayKey = `day:${new Date(Date.now() + 210 * 60000).toISOString().slice(0, 10)}`;
      if (typeof requestKey === "string" && requestKey.trim().length >= 8) {
        const key = text(requestKey, "شناسه ساخت برنامه", 120, 8);
        const dedupeKey = `wgen:${user}:${key}`;
        const prior = await tx.financeAudit.findUnique({ where: { dedupeKey } });
        if (prior) {
          const data = object(prior.data);
          if (Date.now() - prior.createdAt.getTime() > 15 * 60000 || Number(data.cloud_calls || 1) >= 6) {
            throw new ForbiddenException("تعداد تلاش‌های مجاز برای این ساخت برنامه به پایان رسید");
          }
          await tx.financeAudit.update({
            where: { id: prior.id },
            data: { data: { ...data, cloud_calls: Number(data.cloud_calls || 1) + 1 } },
          });
          return sub;
        }
        await this.store.audit(tx, user, user, "workout_gen_used", key, { cloud_calls: 1 }, dedupeKey);
      }
      const used = await tx.featureUsage.upsert({
        where: {
          userId_feature_usageType: {
            userId: user,
            feature: "workout_gen_calls",
            usageType: dayKey,
          },
        },
        create: { userId: user, feature: "workout_gen_calls", usageType: dayKey, count: 0 },
        update: {},
      });
      if (used.count >= 20) {
        throw new ForbiddenException("سقف روزانه ساخت برنامه تمرینی تکمیل شده است");
      }
      await tx.featureUsage.update({
        where: { id: used.id },
        data: { count: { increment: 1 } },
      });
      return sub;
    }, `ai:${user}`);
  }
  async authorizeCoachChat(user: string, requestKey: unknown, hasToolResult = false) {
    const key = text(requestKey, "شناسه گفتگو", 120, 8);
    return this.store.transaction(async (tx) => {
      await this.store.user(tx, user);
      const dedupeKey = `chat:${user}:${key}`;
      const prior = await tx.financeAudit.findUnique({ where: { dedupeKey } });
      if (prior) {
        const data = object(prior.data);
        if (
          !hasToolResult ||
          Date.now() - prior.createdAt.getTime() > 10 * 60000 ||
          Number(data.cloud_calls || 1) >= 4
        )
          throw new ForbiddenException(
            "مهلت یا تعداد فراخوانی این پیام تمام شده است",
          );
        await tx.financeAudit.update({
          where: { id: prior.id },
          data: {
            data: { ...data, cloud_calls: Number(data.cloud_calls || 1) + 1 },
          },
        });
        return { unlimited: Boolean(data.unlimited) };
      }
      const sub = await tx.financeSubscription.findFirst({
        where: {
          userId: user,
          status: "active",
          expiryDate: { gt: new Date() },
        },
      });
      const unlimited =
        !!sub && object(sub.metadata).entitlement_started === true;
      const usageType = `day:${new Date(Date.now() + 210 * 60000).toISOString().slice(0, 10)}`;
      const dailyLimit = unlimited ? 80 : 10;
      const used = await tx.featureUsage.upsert({
        where: {
          userId_feature_usageType: {
            userId: user,
            feature: "coach_chat",
            usageType,
          },
        },
        create: { userId: user, feature: "coach_chat", usageType, count: 0 },
        update: {},
      });
      if (used.count >= dailyLimit)
        throw new ForbiddenException(
          unlimited
            ? "سقف مصرف منصفانه روزانه گفتگوی مربی تکمیل شده است"
            : "سقف ده پیام رایگان مشاوره امروز تمام شده است",
        );
      await tx.featureUsage.update({
        where: { id: used.id },
        data: { count: { increment: 1 } },
      });
      await this.store.audit(
        tx,
        user,
        user,
        "coach_chat_used",
        key,
        { unlimited, cloud_calls: 1 },
        dedupeKey,
      );
      return { unlimited };
    }, `ai:${user}`);
  }
  async authorizeProgressCloud(user: string, requestKey: unknown) {
    const key = text(requestKey, "شناسه تحلیل", 120, 8);
    await this.store.transaction(async (tx) => {
      await this.store.user(tx, user);
      const usage = await tx.financeAudit.findUnique({
        where: { dedupeKey: `usage:${user}:progress_analysis:${key}` },
      });
      if (
        !usage ||
        usage.createdAt.getTime() < Date.now() - 10 * 60000 ||
        object(usage.data).cloud_requested === true
      ) {
        throw new ForbiddenException("شناسه تحلیل معتبر یا استفاده‌نشده نیست");
      }
      await tx.financeAudit.update({
        where: { id: usage.id },
        data: { data: { ...object(usage.data), cloud_requested: true } },
      });
    }, `ai:${user}`);
  }
}
