import { BadRequestException, Injectable } from '@nestjs/common';
import { TransactionStatus, TransactionType } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service';

@Injectable()
export class WalletService {
  constructor(private prisma: PrismaService) {}

  /**
   * Get wallet of user (or create if missing).
   */
  async getWallet(userId: string) {
    const wallet = await this.prisma.wallet.upsert({ where: { userId }, create: { userId, balance: 0 }, update: {},
      include: { transactions: { orderBy: { createdAt: 'desc' }, take: 20 } } });

    return wallet;
  }

  /**
   * Get transaction history for user.
   */
  async getTransactions(userId: string, page = 1, limit = 30) {
    const wallet = await this.getWallet(userId);
    page = Math.max(1, Math.floor(Number(page) || 1));
    limit = Math.min(100, Math.max(1, Math.floor(Number(limit) || 30)));
    const skip = (page - 1) * limit;

    const [total, items] = await Promise.all([
      this.prisma.walletTransaction.count({ where: { walletId: wallet.id } }),
      this.prisma.walletTransaction.findMany({
        where: { walletId: wallet.id },
        orderBy: { createdAt: 'desc' },
        skip,
        take: limit,
      }),
    ]);

    return {
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
      items,
    };
  }

  /**
   * Top up wallet balance.
   */
  async creditBalance(
    userId: string,
    amount: number,
    description: string,
    trackingCode?: string,
  ) {
    if (!Number.isSafeInteger(amount) || amount <= 0 || amount > 100000000) {
      throw new BadRequestException('مبلغ باید بزرگتر از صفر باشد');
    }

    const wallet = await this.getWallet(userId);

    const updated = await this.prisma.$transaction(async (tx) => {
      const w = await tx.wallet.update({
        where: { id: wallet.id },
        data: { balance: { increment: amount } },
      });

      await tx.walletTransaction.create({
        data: {
          walletId: wallet.id,
          amount,
          type: TransactionType.DEPOSIT,
          status: TransactionStatus.SUCCESS,
          description,
          trackingCode,
        },
      });

      return w;
    });

    return updated;
  }

  /**
   * Deduct wallet balance for a service.
   */
  async debitBalance(
    userId: string,
    amount: number,
    type: TransactionType,
    description: string,
  ) {
    if (!Number.isSafeInteger(amount) || amount <= 0 || amount > 100000000) {
      throw new BadRequestException('مبلغ باید بزرگتر از صفر باشد');
    }

    const wallet = await this.getWallet(userId);

    const updated = await this.prisma.$transaction(async (tx) => {
      const changed = await tx.wallet.updateMany({ where: { id: wallet.id, isFrozen: false, balance: { gte: amount } }, data: { balance: { decrement: amount } } });
      if (changed.count !== 1) throw new BadRequestException('موجودی کیف پول کافی نیست یا کیف پول مسدود است');
      const w = await tx.wallet.findUniqueOrThrow({ where: { id: wallet.id } });

      await tx.walletTransaction.create({
        data: {
          walletId: wallet.id,
          amount: -amount,
          type,
          status: TransactionStatus.SUCCESS,
          description,
        },
      });

      return w;
    });

    return updated;
  }
}
