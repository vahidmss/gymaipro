# استقرار وب و PWA پروژه GymAI Pro

## متغیرهای محیطی کلاینت وب (`env.web.json`)
```json
{
  "API_BASE_URL": "http://localhost:3000/api",
  "SOCKET_BASE_URL": "http://localhost:3000",
  "WORDPRESS_API_BASE_URL": "https://gymaipro.ir"
}
```

## ساخت نسخه وب
برای ساخت خروجی Web PWA از اسکریپت استاندارد استفاده کنید:
```powershell
.\scripts\build-web.ps1
```

تمام درخواست‌ها به صورت امن از طریق توکن JWT به سرور NestJS هدایت می‌شوند.
