import { BadRequestException, Injectable, NotFoundException, NotImplementedException, ServiceUnavailableException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios from 'axios';
import { PrismaService } from '../../prisma/prisma.service';
import { WalletService } from '../wallet/wallet.service';
import { RequestPaymentDto } from './dto/payments.dto';
import { Optional } from '@nestjs/common';
import { FinanceService } from '../finance/finance.service';
@Injectable()
export class PaymentsService {
  constructor(private prisma: PrismaService, private config: ConfigService, private wallet: WalletService, @Optional() private finance?: FinanceService) {}
  private enabled() {
    const merchant = String(this.config.get('ZIBAL_MERCHANT_ID') || '').trim();
    const isProd = String(this.config.get('NODE_ENV') || '').trim().toLowerCase() === 'production';
    if (this.config.get('PAYMENTS_ENABLED') !== 'true' || !merchant) {
      throw new ServiceUnavailableException('پرداخت آنلاین در این محیط فعال نشده است');
    }
    if (isProd && merchant.toLowerCase() === 'zibal') {
      throw new ServiceUnavailableException('مرچنت آزمایشی زیبال در محیط تولید مجاز نیست');
    }
  }
  async requestPayment(userId: string, dto: RequestPaymentDto) {
    if (!Number.isSafeInteger(dto.amount) || dto.amount < 1000 || dto.amount > 100000000) throw new BadRequestException('مبلغ نامعتبر است');
    // Reject unsupported fulfillment BEFORE creating a session, charging or debiting a wallet.
    if (dto.orderType !== 'WALLET_TOPUP') throw new NotImplementedException('خرید این خدمت هنوز به قیمت‌گذاری و تحویل سروری متصل نشده است');
    if (dto.gateway && dto.gateway !== 'ZIBAL') throw new BadRequestException('درگاه انتخاب‌شده برای شارژ کیف پول پشتیبانی نمی‌شود');
    this.enabled();
    const callback = this.config.get<string>('ZIBAL_CALLBACK_URL');
    if (!callback) throw new ServiceUnavailableException('آدرس بازگشت پرداخت تنظیم نشده است');
    const session = await this.prisma.paymentSession.create({ data: { userId, amount: dto.amount, gateway: 'ZIBAL', orderType: 'WALLET_TOPUP', orderData: {}, callbackUrl: callback } });
    try {
      const { data } = await axios.post('https://gateway.zibal.ir/v1/request', {
        merchant: this.config.get('ZIBAL_MERCHANT_ID'), amount: dto.amount * 10, callbackUrl: callback,
        orderId: session.id, description: 'شارژ کیف پول GymAI',
      }, { timeout: 15000 });
      if (data.result !== 100 || !/^\d+$/.test(String(data.trackId))) throw new Error('Gateway rejected request');
      const trackId = String(data.trackId);
      await this.prisma.paymentSession.update({ where: { id: session.id }, data: { trackId } });
      return {
        success: true,
        isWalletPayment: false,
        trackId,
        paymentUrl: this.finance?.paymentStartUrl(trackId) || `https://gateway.zibal.ir/start/${trackId}`,
      };
    } catch {
      await this.prisma.paymentSession.updateMany({ where: { id: session.id, status: 'INITIATED' }, data: { status: 'FAILED' } });
      throw new ServiceUnavailableException('خطا در اتصال به درگاه پرداخت');
    }
  }
  async resolveZibalStartTarget(trackId: string) {
    const safeTrack = String(trackId || '').trim();
    if (!/^\d{1,15}$/.test(safeTrack)) {
      throw new BadRequestException('شناسه تراکنش نامعتبر است');
    }
    const [order, session] = await Promise.all([
      this.prisma.financeOrder.findUnique({
        where: { trackId: safeTrack },
        select: { id: true, status: true, kind: true },
      }),
      this.prisma.paymentSession.findFirst({
        where: { trackId: safeTrack, gateway: 'ZIBAL' },
        select: { id: true, status: true },
      }),
    ]);
    if (!order && !session) {
      throw new NotFoundException('تراکنش پرداخت یافت نشد');
    }
    const alreadyFinal =
      (order && ['completed', 'refunded', 'cancelled', 'failed'].includes(order.status)) ||
      (session && ['SUCCESS', 'FAILED', 'CANCELLED'].includes(session.status));
    const scheme = String(this.config.get<string>('APP_DEEP_LINK_SCHEME', 'gymaipro') || 'gymaipro').replace(/[^a-z0-9+.-]/gi, '');
    return {
      trackId: safeTrack,
      alreadyFinal: Boolean(alreadyFinal),
      status: order?.status || session?.status || 'pending',
      targetUrl: `https://gateway.zibal.ir/start/${safeTrack}`,
      appDeepLink: `${scheme}://wallet/topup?trackId=${safeTrack}`,
    };
  }
  async verifyZibalCallback(trackId: string, success: string, status: string) {
    if (this.finance) {
      const current = await this.prisma.financeOrder.findUnique({ where: { trackId: trackId || '' } });
      if (current) {
        let result = this.finance.receipt(current);
        if (!['completed', 'refunded'].includes(current.status) && success === '1') {
          try { result = await this.finance.verifyTrack(trackId); }
          catch {
            // A gateway timeout does not cancel the intent or grant an entitlement.
            result = this.finance.receipt(await this.prisma.financeOrder.findUniqueOrThrow({ where: { id: current.id } }));
            if (!['completed', 'refunded'].includes(result.status)) result.message = 'تأیید درگاه هنوز انجام نشده است؛ در اپ دوباره بررسی کنید';
          }
        }
        const ok = result.status === 'completed';
        const scheme = String(this.config.get<string>('APP_DEEP_LINK_SCHEME', 'gymaipro') || 'gymaipro').replace(/[^a-z0-9+.-]/gi, '');
        const path = current.kind === 'WALLET_TOPUP' ? `${scheme}://wallet/topup` : current.kind === 'COACH_PLAN' ? `${scheme}://payment/coach-plan` : `${scheme}://payment/trainer`;
        const query = new URLSearchParams({ status: ok ? 'success' : result.status === 'refunded' ? 'refunded' : 'pending',
          transaction_id: current.id, orderId: current.id, session_id: current.id, trackId, success: ok ? '1' : '0' });
        return { status: ok ? 'SUCCESS' : result.status === 'refunded' ? 'REFUNDED' : 'PENDING', message: result.message, refNumber: result.refNumber,
          deepLink: `${path}?${query.toString()}` };
      }
    }
    const failed = { status: 'FAILED', message: 'پرداخت تأیید نشد', refNumber: null as string | null };
    if (!/^\d{1,30}$/.test(trackId || '')) return failed;
    const session = await this.prisma.paymentSession.findFirst({ where: { trackId, gateway: 'ZIBAL' } });
    if (!session) return failed;
    if (session.status === 'SUCCESS') return { status: 'SUCCESS', message: 'این پرداخت قبلاً اعمال شده است', refNumber: session.refNumber };
    if (success !== '1') {
      // Query strings cannot downgrade or cancel a concurrently verified payment.
      return { ...failed, status: 'CANCELLED', message: 'پرداخت در این بازگشت تأیید نشده است' };
    }
    try {
      this.enabled();
      const { data } = await axios.post('https://gateway.zibal.ir/v1/verify', { merchant: this.config.get('ZIBAL_MERCHANT_ID'), trackId: Number(trackId) }, { timeout: 15000 });
      if (![100, 201].includes(data.result) || Number(data.amount) !== session.amount * 10 || session.orderType !== 'WALLET_TOPUP') return failed;
      const refNumber = String(data.refNumber || trackId);
      await this.prisma.$transaction(async tx => {
        await tx.$queryRaw`SELECT id FROM payment_sessions WHERE id = ${session.id} FOR UPDATE`;
        const current = await tx.paymentSession.findUniqueOrThrow({ where: { id: session.id } });
        if (current.status === 'SUCCESS') return;
        if (current.amount !== session.amount || current.orderType !== 'WALLET_TOPUP') throw new Error('Payment changed');
        const wallet = await tx.wallet.upsert({ where: { userId: session.userId }, create: { userId: session.userId, balance: 0 }, update: {} });
        await tx.wallet.update({ where: { id: wallet.id }, data: { balance: { increment: session.amount } } });
        await tx.walletTransaction.create({ data: { walletId: wallet.id, amount: session.amount, type: 'DEPOSIT', status: 'SUCCESS', trackingCode: session.id, description: 'شارژ تأییدشده درگاه' } });
        await tx.paymentSession.update({ where: { id: session.id }, data: { status: 'SUCCESS', refNumber } });
      });
      return { status: 'SUCCESS', message: 'شارژ کیف پول با موفقیت انجام شد', refNumber };
    } catch { return { ...failed, message: 'تأیید پرداخت در دسترس نیست؛ دوباره بررسی کنید' }; }
  }
}
