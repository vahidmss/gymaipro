import 'package:flutter/foundation.dart';

/// جلوگیری از استفادهٔ credentialهای سرور-محور در کلاینت (موبایل و وب).
///
/// ارسال پیامک، درگاه پرداخت و کلیدهای OpenAI صرفاً باید از طریق بک‌اند NestJS
/// انجام شوند و هرگز داخل کلاینت قرار نگیرند.
class ClientSecretGuard {
  const ClientSecretGuard._();

  static bool get isWebClient => kIsWeb;

  /// credential پیامک/OTP سمت کلاینت روی همه پلتفرم‌ها مسدود است.
  static bool get blocksClientSmsCredentials => true;

  /// درخواست مستقیم API درگاه پرداخت سمت کلاینت روی همه پلتفرم‌ها مسدود است.
  static bool get blocksDirectPaymentGatewayApi => true;
}
