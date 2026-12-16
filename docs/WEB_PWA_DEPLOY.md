# استقرار وب و PWA پروژه GymAI Pro

## متغیرهای محیطی کلاینت وب (`env.web.json`)
```json
{
  "API_BASE_URL": "https://api.gymaipro.ir/api",
  "SOCKET_BASE_URL": "https://api.gymaipro.ir",
  "BACKEND_HEALTHCHECK_URL": "https://api.gymaipro.ir/api/health/ready",
  "ONLINE_PAYMENT_ENABLED": "true",
  "FIREBASE_PUSH_ENABLED": "true",
  "OPENAI_USE_PROXY": "true"
}
```

## ساخت نسخه وب
برای ساخت خروجی Web PWA از اسکریپت استاندارد استفاده کنید:
```powershell
.\scripts\build-web.ps1
```

تمام درخواست‌ها (API، Socket.IO، AI Proxy، پرداخت و محتوای آکادمی) به صورت امن از طریق HTTPS و توکن JWT به سرور NestJS روی `https://api.gymaipro.ir` هدایت می‌شوند. هیچ کلید یا رمز بک‌اندی نباید در `env.web.json` قرار گیرد.
