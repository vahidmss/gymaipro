import { BadRequestException, Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PaymentGateway, PaymentStatus, TransactionType } from '@prisma/client';
import axios from 'axios';
import { PrismaService } from '../../prisma/prisma.service';
import { WalletService } from '../wallet/wallet.service';
import { RequestPaymentDto } from './dto/payments.dto';

@Injectable()
export class PaymentsService {
  private readonly logger = new Logger(PaymentsService.name);
  private readonly zibalMerchant: string;
  private readonly zibalCallbackUrl: string;

  constructor(
    private prisma: PrismaService,
    private configService: ConfigService,
    private walletService: WalletService,
  ) {
    this.zibalMerchant = this.configService.get<string>('ZIBAL_MERCHANT_ID', '68cd4851a45c720017e12178');
    this.zibalCallbackUrl = this.configService.get<string>(
      'ZIBAL_CALLBACK_URL',
      'http://localhost:3000/api/payments/callback/zibal',
    );
  }

  /**
   * Request payment (Zibal Gateway or Wallet direct).
   */
  async requestPayment(userId: string, dto: RequestPaymentDto) {
    const { amount, orderType, orderData, gateway = 'ZIBAL' } = dto;

    if (amount <= 0) {
      throw new BadRequestException('مبلغ نامعتبر است');
    }

    // 1. Direct payment from Wallet
    if (gateway === 'WALLET') {
      await this.walletService.debitBalance(
        userId,
        amount,
        TransactionType.PROGRAM_PURCHASE,
        `پرداخت هزینه ${orderType} از کیف پول`,
      );

      // Fulfill order immediately
      await this.fulfillOrder(userId, orderType, orderData);

      return {
        success: true,
        isWalletPayment: true,
        message: 'پرداخت با موفقیت از موجودی کیف پول انجام شد',
      };
    }

    // 2. Gateway payment (Zibal)
    const session = await this.prisma.paymentSession.create({
      data: {
        userId,
        amount,
        gateway: PaymentGateway.ZIBAL,
        status: PaymentStatus.INITIATED,
        orderType,
        orderData: orderData || {},
        callbackUrl: this.zibalCallbackUrl,
      },
    });

    try {
      // Zibal expects amounts in Rials (Toman * 10)
      const amountInRials = amount * 10;

      const response = await axios.post(
        'https://gateway.zibal.ir/v1/request',
        {
          merchant: this.zibalMerchant,
          amount: amountInRials,
          callbackUrl: this.zibalCallbackUrl,
          description: `پرداخت سفارش ${orderType} در GymAI Pro`,
          orderId: session.id,
        },
        { timeout: 15000 },
      );

      if (response.data?.result === 100) {
        const trackId = response.data.trackId.toString();

        await this.prisma.paymentSession.update({
          where: { id: session.id },
          data: { trackId },
        });

        const paymentUrl = `https://gateway.zibal.ir/start/${trackId}`;

        return {
          success: true,
          isWalletPayment: false,
          trackId,
          paymentUrl,
        };
      } else {
        this.logger.error(`Zibal request error: ${JSON.stringify(response.data)}`);
        throw new BadRequestException(
          `خطای درگاه زیبال: ${response.data?.message || 'امکان اتصال به درگاه فراهم نشد'}`,
        );
      }
    } catch (error) {
      this.logger.error('Zibal error', error);
      throw new BadRequestException('خطا در اتصال به درگاه پرداخت زیبال');
    }
  }

  /**
   * Verify Zibal payment callback.
   */
  async verifyZibalCallback(trackId: string, success: string, status: string) {
    const session = await this.prisma.paymentSession.findFirst({
      where: { trackId },
    });

    if (!session) {
      return {
        status: 'FAILED',
        message: 'تراکنشی با این شناسه یافت نشد',
      };
    }

    if (session.status === PaymentStatus.SUCCESS) {
      return {
        status: 'SUCCESS',
        message: 'این تراکنش قبلاً با موفقیت تایید و اعمال شده است',
        refNumber: session.refNumber,
      };
    }

    if (success !== '1') {
      await this.prisma.paymentSession.update({
        where: { id: session.id },
        data: { status: PaymentStatus.CANCELLED },
      });
      return {
        status: 'CANCELLED',
        message: 'پرداخت توسط کاربر لغو شد یا ناموفق بود',
      };
    }

    try {
      const response = await axios.post(
        'https://gateway.zibal.ir/v1/verify',
        {
          merchant: this.zibalMerchant,
          trackId: Number(trackId),
        },
        { timeout: 15000 },
      );

      const result = response.data?.result;

      if (result === 100 || result === 201) {
        const refNumber = response.data.refNumber?.toString() || trackId;

        // Mark session SUCCESS
        await this.prisma.paymentSession.update({
          where: { id: session.id },
          data: {
            status: PaymentStatus.SUCCESS,
            refNumber,
          },
        });

        // Fulfill the order
        await this.fulfillOrder(session.userId, session.orderType, session.orderData, session.amount, refNumber);

        return {
          status: 'SUCCESS',
          message: 'پرداخت با موفقیت انجام شد',
          amount: session.amount,
          refNumber,
        };
      } else {
        await this.prisma.paymentSession.update({
          where: { id: session.id },
          data: { status: PaymentStatus.FAILED },
        });

        return {
          status: 'FAILED',
          message: `تایید پرداخت ناموفق بود: ${response.data?.message || 'کد خطا ' + result}`,
        };
      }
    } catch (error) {
      this.logger.error('Zibal verify error', error);
      return {
        status: 'FAILED',
        message: 'خطا در ارتباط با سرور زیبال جهت تایید پرداخت',
      };
    }
  }

  /**
   * Helper to execute order actions upon successful payment.
   */
  private async fulfillOrder(
    userId: string,
    orderType: string,
    orderData: any,
    amount?: number,
    refNumber?: string,
  ) {
    if (orderType === 'WALLET_TOPUP' && amount) {
      await this.walletService.creditBalance(
        userId,
        amount,
        `شارژ آنلاین کیف پول از درگاه زیبال (پیگیری: ${refNumber})`,
        refNumber,
      );
    }

    // Award bonus points on payment
    await this.prisma.profile.update({
      where: { userId },
      data: { points: { increment: 50 } },
    });
  }
}
