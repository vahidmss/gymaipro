import { Injectable, ServiceUnavailableException } from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import axios from "axios";

@Injectable()
export class ZibalGateway {
  constructor(private config: ConfigService) {}
  private merchant() {
    const merchant = String(this.config.get<string>("ZIBAL_MERCHANT_ID") || "").trim();
    const isProd = String(this.config.get<string>("NODE_ENV") || "").trim().toLowerCase() === "production";
    if (this.config.get("PAYMENTS_ENABLED") !== "true" || !merchant)
      throw new ServiceUnavailableException(
        "پرداخت آنلاین در این محیط فعال نشده است",
      );
    if (isProd && merchant.toLowerCase() === "zibal")
      throw new ServiceUnavailableException(
        "مرچنت آزمایشی زیبال در محیط تولید مجاز نیست",
      );
    return merchant;
  }
  ready() {
    this.merchant();
  }
  startUrl(trackId: string): string {
    const safeTrack = String(trackId || "").trim();
    if (!/^\d{1,15}$/.test(safeTrack)) {
      throw new ServiceUnavailableException("شناسه درگاه نامعتبر است");
    }
    const customBridge = String(
      this.config?.get?.<string>("ZIBAL_START_BRIDGE_URL") || "",
    )
      .trim()
      .replace(/\/+$/, "");
    if (customBridge) {
      return `${customBridge}/${safeTrack}`;
    }
    const callbackUrl = String(
      this.config?.get?.<string>("ZIBAL_CALLBACK_URL") || "",
    ).trim();
    if (/^https?:\/\/.+\/payments\/callback\/zibal$/i.test(callbackUrl)) {
      return callbackUrl.replace(
        /\/payments\/callback\/zibal$/i,
        `/payments/start/${safeTrack}`,
      );
    }
    return `https://gateway.zibal.ir/start/${safeTrack}`;
  }
  async request(id: string, amountRial: number) {
    const merchant = this.merchant();
    const isProd = String(this.config.get<string>("NODE_ENV") || "").trim().toLowerCase() === "production";
    const callbackUrl = String(this.config.get<string>("ZIBAL_CALLBACK_URL") || "").trim();
    const validCallback = isProd ? /^https:\/\//.test(callbackUrl) : /^https?:\/\//.test(callbackUrl);
    if (!callbackUrl || !validCallback)
      throw new ServiceUnavailableException(
        "آدرس بازگشت پرداخت تنظیم نشده است",
      );
    const { data } = await axios.post(
      "https://gateway.zibal.ir/v1/request",
      {
        merchant,
        amount: amountRial,
        callbackUrl,
        orderId: id,
        description: "خرید خدمات GymAI",
      },
      { timeout: 15000 },
    );
    if (data.result !== 100 || !/^\d{1,15}$/.test(String(data.trackId)))
      throw new ServiceUnavailableException("درخواست درگاه پذیرفته نشد");
    return String(data.trackId);
  }
  async verify(trackId: string) {
    const merchant = this.merchant();
    if (!/^\d{1,15}$/.test(trackId) || !Number.isSafeInteger(Number(trackId)))
      throw new ServiceUnavailableException("شناسه درگاه نامعتبر است");
    const { data } = await axios.post(
      "https://gateway.zibal.ir/v1/verify",
      { merchant, trackId: Number(trackId) },
      { timeout: 15000 },
    );
    return data as {
      result: number;
      amount?: number;
      refNumber?: string | number;
      orderId?: string;
      status?: number;
    };
  }
  async inquiry(trackId: string) {
    const merchant = this.merchant();
    if (!/^\d{1,15}$/.test(trackId) || !Number.isSafeInteger(Number(trackId)))
      throw new ServiceUnavailableException("شناسه درگاه نامعتبر است");
    const { data } = await axios.post(
      "https://gateway.zibal.ir/v1/inquiry",
      { merchant, trackId: Number(trackId) },
      { timeout: 15000 },
    );
    return data as {
      result: number;
      amount?: number;
      refNumber?: string | number;
      orderId?: string;
      status?: number;
    };
  }
}
