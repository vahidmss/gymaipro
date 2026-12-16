import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios from 'axios';

@Injectable()
export class SmsService {
  private readonly logger = new Logger(SmsService.name);
  private readonly baseUrl: string;
  private readonly username: string;
  private readonly password: string;
  private readonly otpBodyId: number;
  private readonly trainerRequestBodyId: number;
  private readonly userPurchaseBodyId: number;

  constructor(private configService: ConfigService) {
    this.baseUrl = this.configService.get<string>(
      'SMS_API_BASE_URL',
      'https://rest.payamak-panel.com/api/SendSMS/BaseServiceNumber',
    );
    this.username = this.configService.get<string>('SMS_API_USERNAME', '');
    this.password = this.configService.get<string>('SMS_API_PASSWORD', '');
    this.otpBodyId = Number(this.configService.get<number>('SMS_API_BODY_ID_OTP', 450343));
    this.trainerRequestBodyId = Number(
      this.configService.get<number>('SMS_BODY_ID_TRAINER_PROGRAM_REQUEST', 450989),
    );
    this.userPurchaseBodyId = Number(
      this.configService.get<number>('SMS_BODY_ID_USER_PROGRAM_PURCHASE', 450988),
    );
  }

  /**
   * Normalizes phone number into 09XXXXXXXXX or 9XXXXXXXXX as needed by Iranian SMS gateways.
   */
  private normalizePhone(phone: string): string {
    let clean = phone.replace(/\D/g, '');
    if (clean.startsWith('98')) {
      clean = '0' + clean.substring(2);
    } else if (!clean.startsWith('0') && clean.length === 10) {
      clean = '0' + clean;
    }
    return clean;
  }

  /**
   * Send pattern SMS via Payamito / IPPanel BaseServiceNumber.
   */
  async sendPattern(phone: string, bodyId: number, parameters: string[]): Promise<boolean> {
    const nodeEnv = String(this.configService.get('NODE_ENV') || '').trim().toLowerCase();
    if (this.configService.get('SMS_TRANSPORT') === 'console') {
      if (nodeEnv !== 'development' && nodeEnv !== 'test') return false;
      this.logger.log('Local SMS simulator: delivery skipped (development only).');
      return true;
    }
    const normalizedPhone = this.normalizePhone(phone);
    const text = parameters.map((p) => p.replace(/[;\r\n]+/g, ' ').trim()).join(';');

    if (!this.username || !this.password || !bodyId) {
      if (nodeEnv !== 'development' && nodeEnv !== 'test') {
        this.logger.error('SMS credentials are required outside local development/test');
        return false;
      }
      this.logger.warn(
        `[DEV SMS SIMULATOR] Payamito credentials or BodyID not set. To: ${normalizedPhone}, BodyID: ${bodyId}`,
      );
      return true; // Simulate success only in explicit dev/test
    }

    try {
      const response = await axios.post(
        this.baseUrl,
        new URLSearchParams({
          username: this.username,
          password: this.password,
          to: normalizedPhone,
          text: text,
          bodyId: bodyId.toString(),
        }).toString(),
        {
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            Accept: 'application/json',
          },
          timeout: 15000,
        },
      );

      const data = response.data as Record<string, any> | undefined;
      const retStatus = Number(data?.RetStatus ?? data?.retStatus);
      const rawValue = String(data?.Value ?? data?.value ?? '').trim();
      const numericValue = Number(rawValue);
      const accepted =
        retStatus === 1 &&
        rawValue.length >= 4 &&
        Number.isFinite(numericValue) &&
        numericValue > 0;

      if (!accepted) {
        this.logger.error(
          `Payamito SMS gateway rejected message (RetStatus=${retStatus}, StrRetStatus=${String(data?.StrRetStatus ?? '')})`,
        );
        return false;
      }

      this.logger.log(`Payamito SMS accepted (RetStatus=${retStatus})`);
      return true;
    } catch (error) {
      this.logger.error('Payamito SMS request failed', axios.isAxiosError(error) ? error.response?.status : 'Unknown transport error');
      return false;
    }
  }

  /**
   * Sends OTP verification code.
   */
  async sendOtp(phone: string, code: string): Promise<boolean> {
    if (this.configService.get('NODE_ENV') === 'development' &&
        this.configService.get('SMS_TRANSPORT') === 'console') {
      this.logger.log(`[LOCAL OTP] ${this.normalizePhone(phone)} -> ${code}`);
    }
    return this.sendPattern(phone, this.otpBodyId, [code]);
  }

  /**
   * Notify trainer of new program request.
   */
  async notifyTrainerOfRequest(phone: string, trainerName: string): Promise<boolean> {
    return this.sendPattern(phone, this.trainerRequestBodyId, [trainerName]);
  }

  /**
   * Notify user of program purchase confirmation.
   */
  async notifyUserOfPurchase(phone: string, userName: string): Promise<boolean> {
    return this.sendPattern(phone, this.userPurchaseBodyId, [userName]);
  }
}
