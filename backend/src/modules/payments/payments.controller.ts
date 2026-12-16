import { Body, Controller, Get, GoneException, Param, Post, Query, Res, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Response } from 'express';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Public } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RateLimit } from '../../common/guards/rate-limit.guard';
import { RequestPaymentDto } from './dto/payments.dto';
import { PaymentsService } from './payments.service';

@ApiTags('Payments & Gateways')
@Controller('payments')
export class PaymentsController {
  constructor(private readonly paymentsService: PaymentsService) {}

  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Post('request')
  @ApiOperation({ summary: 'مسیر منسوخ پرداخت — از POST /api/finance/checkout استفاده کنید' })
  async requestPayment(
    @CurrentUser('id') _userId: string,
    @Body() _dto: RequestPaymentDto,
  ) {
    throw new GoneException('این مسیر منسوخ شده است؛ لطفاً از POST /api/finance/checkout استفاده کنید.');
  }

  @Public()
  @RateLimit(60, 60)
  @Get('start/:trackId')
  @ApiOperation({ summary: 'صفحه انتقال امن به درگاه زیبال با ارسال الزامی هدر Referer دامنه ثبت‌شده (شاپرک)' })
  async zibalStart(@Param('trackId') trackId: string, @Res() res: Response) {
    const target = await this.paymentsService.resolveZibalStartTarget(trackId);
    const escape = (value: unknown) =>
      String(value ?? '').replace(/[&<>"']/g, (char) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[char]!);

    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
    res.setHeader('Referrer-Policy', 'origin');

    if (target.alreadyFinal) {
      const html = `<!DOCTYPE html>
<html dir="rtl" lang="fa">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>وضعیت تراکنش — GymAI Pro</title>
  <style>
    body { font-family: system-ui, -apple-system, sans-serif; display: flex; align-items: center; justify-content: center; height: 100vh; margin: 0; background: #0f172a; color: #fff; }
    .card { background: #1e293b; padding: 2rem; border-radius: 1.5rem; text-align: center; max-width: 400px; width: 90%; box-shadow: 0 10px 25px rgba(0,0,0,0.5); }
    .btn { display: inline-block; background: #3b82f6; color: #fff; padding: 0.75rem 1.5rem; border-radius: 0.75rem; text-decoration: none; font-weight: bold; margin-top: 1rem; }
  </style>
</head>
<body>
  <div class="card">
    <h2>این تراکنش قبلاً نهایی شده است</h2>
    <p>لطفاً به اپلیکیشن GymAI Pro بازگردید تا وضعیت نهایی سفارش را مشاهده کنید.</p>
    <a class="btn" href="${escape(target.appDeepLink)}">بازگشت به اپلیکیشن</a>
  </div>
</body>
</html>`;
      return res.status(200).send(html);
    }

    // Client-side navigation from our registered HTTPS origin guarantees browsers
    // (including Android Custom Tabs, iOS Safari, and mobile WebViews) send a valid
    // Shaparak-compliant Referer header to https://gateway.zibal.ir/start/{trackId}.
    const safeUrl = escape(target.targetUrl);
    const html = `<!DOCTYPE html>
<html dir="rtl" lang="fa">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="referrer" content="origin">
  <title>انتقال به درگاه پرداخت زیبال — GymAI Pro</title>
  <style>
    body { font-family: system-ui, -apple-system, sans-serif; display: flex; align-items: center; justify-content: center; height: 100vh; margin: 0; background: #0f172a; color: #fff; }
    .card { background: #1e293b; padding: 2rem; border-radius: 1.5rem; text-align: center; max-width: 400px; width: 90%; box-shadow: 0 10px 25px rgba(0,0,0,0.5); }
    p { color: #94a3b8; font-size: 0.95rem; line-height: 1.6; }
    .btn { display: inline-block; background: #10b981; color: #fff; padding: 0.75rem 1.5rem; border-radius: 0.75rem; text-decoration: none; font-weight: bold; margin-top: 1rem; }
  </style>
</head>
<body>
  <div class="card">
    <h2>در حال انتقال به درگاه پرداخت زیبال...</h2>
    <p>لطفاً چند لحظه صبر کنید. در صورت عدم انتقال خودکار، دکمه زیر را لمس کنید.</p>
    <a id="zibal-go" class="btn" href="${safeUrl}" referrerpolicy="origin">ورود به درگاه پرداخت</a>
  </div>
  <script>
    (function () {
      var link = document.getElementById('zibal-go');
      if (link) {
        link.click();
        setTimeout(function () { window.location.assign(link.href); }, 1500);
      }
    })();
  </script>
</body>
</html>`;
    return res.status(200).send(html);
  }

  @Public()
  @RateLimit(30, 60)
  @Get('callback/zibal')
  @ApiOperation({ summary: 'کال‌بک بازگشت از درگاه زیبال پس از پرداخت' })
  async zibalCallback(
    @Query('trackId') trackId: string,
    @Query('success') success: string,
    @Query('status') status: string,
    @Res() res: Response,
  ) {
    const result = await this.paymentsService.verifyZibalCallback(trackId, success, status);

    // Render clean Persian HTML receipt
    const isSuccess = result.status === 'SUCCESS';
    const isPending = result.status === 'PENDING';
    const isRefunded = result.status === 'REFUNDED';
    const escape = (value: unknown) => String(value ?? '').replace(/[&<>"']/g, char => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[char]!);
    const deepLink = 'deepLink' in result ? String(result.deepLink) : `gymaipro://wallet/topup?status=${isSuccess ? 'success' : 'failed'}`;
    const html = `
      <!DOCTYPE html>
      <html dir="rtl" lang="fa">
      <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>نتیجه تراکنش GymAI Pro</title>
        <style>
          body { font-family: system-ui, -apple-system, sans-serif; display: flex; align-items: center; justify-content: center; height: 100vh; margin: 0; background: #0f172a; color: #fff; }
          .card { background: #1e293b; padding: 2rem; border-radius: 1.5rem; text-align: center; max-width: 400px; width: 90%; box-shadow: 0 10px 25px rgba(0,0,0,0.5); }
          .icon { font-size: 3.5rem; margin-bottom: 1rem; color: ${isSuccess ? '#10b981' : '#ef4444'}; }
          h2 { margin: 0 0 0.5rem; }
          p { color: #94a3b8; font-size: 0.95rem; line-height: 1.6; }
          .ref { background: #0f172a; padding: 0.75rem; border-radius: 0.75rem; font-family: monospace; color: #38bdf8; margin: 1rem 0; }
          .btn { display: inline-block; background: #3b82f6; color: #fff; padding: 0.75rem 1.5rem; border-radius: 0.75rem; text-decoration: none; font-weight: bold; margin-top: 1rem; }
        </style>
      </head>
      <body>
        <div class="card">
          <div class="icon">${isSuccess ? '✓' : isPending ? '…' : isRefunded ? '↩' : '✗'}</div>
          <h2>${isSuccess ? 'پرداخت موفقیت‌آمیز بود' : isPending ? 'در انتظار تأیید پرداخت' : isRefunded ? 'بازپرداخت به کیف پول' : 'پرداخت ناموفق'}</h2>
          <p>${escape(result.message)}</p>
          ${result.refNumber ? `<div class="ref">شماره پیگیری: ${escape(result.refNumber)}</div>` : ''}
          <a href="${escape(deepLink)}" class="btn">بازگشت به اپلیکیشن GymAI Pro</a>
        </div>
      </body>
      </html>
    `;

    return res.status(200).send(html);
  }
}
