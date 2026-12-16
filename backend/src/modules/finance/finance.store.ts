import {
  ForbiddenException,
  Injectable,
  BadRequestException,
  NotFoundException,
} from "@nestjs/common";
import { Prisma, TransactionType } from "@prisma/client";
import { PrismaService } from "../../prisma/prisma.service";
import { RealtimeService } from "../../common/realtime.module";
import { integer, MAX_RIAL, walletRials } from "./finance.rules";

export type FinanceTx = Prisma.TransactionClient;
@Injectable()
export class FinanceStore {
  constructor(
    readonly prisma: PrismaService,
    private events: RealtimeService,
  ) {}
  async transaction<T>(work: (tx: FinanceTx) => Promise<T>, scopeKey?: string): Promise<T> {
    return this.prisma.$transaction(
      async (tx) => {
        if (scopeKey) {
          // Scoped advisory lock prevents unrelated entities from serializing behind one global lock.
          await tx.$queryRaw`SELECT 1 AS locked FROM pg_advisory_xact_lock(hashtext(${`finance:${scopeKey}`}))`;
        } else {
          // Serializes short financial transitions that span global coupon quotas. Never hold across network calls.
          await tx.$queryRaw`SELECT 1 AS locked FROM pg_advisory_xact_lock(725310491::bigint)`;
        }
        return work(tx);
      },
      { maxWait: 10000, timeout: 15000 },
    );
  }
  async user(tx: FinanceTx, id: string) {
    const user = await tx.user.findUnique({ where: { id } });
    if (!user || !user.isActive || user.isBanned)
      throw new ForbiddenException("حساب فعال نیست");
    return user;
  }
  async admin(id: string, tx: FinanceTx = this.prisma) {
    const user = await this.user(tx, id);
    if (user.role !== "ADMIN")
      throw new ForbiddenException("دسترسی مدیر لازم است");
    return user;
  }
  async visible(actor: string, owner: string) {
    if (actor !== owner) await this.admin(actor);
  }
  changed(...users: string[]) {
    for (const user of new Set(users)) {
      this.events.user(user, "finance_changed", { refresh: true });
      this.events.user(user, "notification_changed", { refresh: true });
    }
  }
  async audit(
    tx: FinanceTx,
    actorId: string,
    userId: string,
    action: string,
    entityId: string,
    data: Prisma.InputJsonValue = {},
    dedupeKey?: string,
  ) {
    return tx.financeAudit.create({
      data: { actorId, userId, action, entityId, data, dedupeKey },
    });
  }
  async notify(
    tx: FinanceTx,
    userId: string,
    title: string,
    body: string,
    data: Prisma.InputJsonValue = {},
  ) {
    await tx.notification.create({
      data: { userId, title, body, type: "PAYMENT", data },
    });
  }
  async walletDelta(
    tx: FinanceTx,
    userId: string,
    deltaRial: number,
    type: TransactionType,
    description: string,
    reference: string,
  ) {
    integer(Math.abs(deltaRial), "مبلغ");
    await tx.wallet.upsert({
      where: { userId },
      create: { userId },
      update: {},
    });
    await tx.$queryRaw`SELECT id FROM wallets WHERE "userId" = ${userId} FOR UPDATE`;
    const wallet = await tx.wallet.findUniqueOrThrow({ where: { userId } });
    if (wallet.isFrozen && deltaRial < 0)
      throw new BadRequestException("کیف پول مسدود است");
    const before = walletRials(wallet.balance);
    const after = before + deltaRial;
    if (after < 0)
      throw new BadRequestException({
        message: "موجودی کیف پول کافی نیست",
        code: "INSUFFICIENT_BALANCE",
      });
    integer(after, "موجودی", 0, MAX_RIAL);
    if (deltaRial === 0) return wallet;
    // The lock prevents read/overwrite loss even against legacy atomic updates.
    const saved = await tx.wallet.update({
      where: { id: wallet.id },
      data: { balance: after / 10 },
    });
    await tx.walletTransaction.create({
      data: {
        walletId: wallet.id,
        amount: deltaRial / 10,
        balanceBeforeRial: BigInt(before),
        balanceAfterRial: BigInt(after),
        type,
        status: "SUCCESS",
        description,
        trackingCode: reference,
      },
    });
    await this.audit(tx, userId, userId, "wallet_ledger", reference, {
      amount: deltaRial,
      balance_before: before,
      balance_after: after,
      wallet_id: wallet.id,
    });
    return saved;
  }
  async ownedOrder(tx: FinanceTx, actor: string, id: string) {
    const row = await tx.financeOrder.findUnique({ where: { id } });
    if (!row) throw new NotFoundException("تراکنش یافت نشد");
    if (row.userId !== actor) await this.admin(actor, tx);
    return row;
  }
}
