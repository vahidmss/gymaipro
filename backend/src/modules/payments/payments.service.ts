import { BadRequestException, Injectable, NotImplementedException, ServiceUnavailableException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios from 'axios';
import { PrismaService } from '../../prisma/prisma.service';
import { WalletService } from '../wallet/wallet.service';
import { RequestPaymentDto } from './dto/payments.dto';
@Injectable()
export class PaymentsService {
  constructor(private prisma: PrismaService, private config: ConfigService, private wallet: WalletService) {}
  private enabled() {
    if (this.config.get('PAYMENTS_ENABLED') !== 'true' || !this.config.get('ZIBAL_MERCHANT_ID')) throw new ServiceUnavailableException('پرداخت آنلاین در این محیط فعال نشده است');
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
      return { success: true, isWalletPayment: false, trackId, paymentUrl: `https://gateway.zibal.ir/start/${trackId}` };
    } catch {
      await this.prisma.paymentSession.updateMany({ where: { id: session.id, status: 'INITIATED' }, data: { status: 'FAILED' } });
      throw new ServiceUnavailableException('خطا در اتصال به درگاه پرداخت');
    }
  }
  async verifyZibalCallback(trackId: string, success: string, status: string) {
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
