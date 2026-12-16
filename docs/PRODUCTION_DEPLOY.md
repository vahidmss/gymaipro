# راهنمای استقرار و نگهداری سرور پروداکشن GymAI Pro (`api.gymaipro.ir`)

> **تاریخ راه‌اندازی و مهاجرت کامل:** 2026-12-16  
> **دامنه API و WebSocket:** `https://api.gymaipro.ir`  
> **سرور میزبان:** Ubuntu 24.04 LTS (`87.248.156.175`، پورت SSH: `9011`)  
> **ایزوله‌سازی کامل از Niventa:** تمامی منابع GymAI Pro (کاربر لینوکس، پورت، دایرکتوری، فایل محیط، سرویس systemd، نقش و دیتابیس PostgreSQL، فایل Nginx، زون‌های Rate-Limit و بکاپ روزانه) ۱۰۰٪ از پروژه `niventa` جدا هستند و کاربر دیتابیس `gymaipro_app` هیچ دسترسی به دیتابیس‌های `niventa` ندارد.

---

## ۱. معماری و مسیرهای سرور پروداکشن

| بخش | مسیر / مقدار GymAI Pro | وضعیت ایزولاسیون |
|---|---|---|
| **کاربر سیستم (غیر-root)** | `gymaiproapp` (`/usr/sbin/nologin`) | مجزا از `niventaapp` |
| **سورس و بیلد بک‌اند** | `/opt/gymaipro-api` | مجزا از `/opt/niventa-api` |
| **پورت داخلی Loopback** | `127.0.0.1:3001` (بسته به اینترنت) | مجزا از پورت `3000` نیونتا |
| **سرویس Systemd** | `/etc/systemd/system/gymaipro-api.service` | سخت‌سازی‌شده (`ProtectSystem=strict`, `NoNewPrivileges=true`) |
| **تنظیمات و اسرار محیط** | `/etc/gymaipro/env` (`0640 root:gymaiproapp`) | مجزا از `/etc/niventa/env` |
| **کلید FCM Push** | `/etc/gymaipro/firebase-service-account.json` (`0640`) | فقط خواندنی برای `gymaiproapp` |
| **فایل‌های آپلودی** | `/var/lib/gymaipro/uploads` (`0750 gymaiproapp`) | پایدار خارج از دایرکتوری سورس |
| **دیتابیس PostgreSQL 16** | دیتابیس `gymaipro` با مالک `gymaipro_app` (`NOSUPERUSER`) | `REVOKE ALL FROM PUBLIC`؛ بدون دسترسی به `niventa` |
| **پروکسی Nginx و HTTPS** | `/etc/nginx/sites-available/gymaipro` + `/etc/nginx/conf.d/gymaipro-ratelimit.conf` | TLS 1.2/1.3 (Let's Encrypt)، HTTP→HTTPS 301، WebSocket `/socket.io/`، بلاک `/api/docs` |
| **بکاپ روزانه خودکار** | `/var/backups/gymaipro/` (کرون `/etc/cron.d/gymaipro-backup` ساعت `03:30 UTC`) | فقط دیتابیس `gymaipro` با نگهداری ۱۴ روزه (`0600`) |

---

## ۲. وضعیت مهاجرت دیتابیس و راستی‌آزمایی

- **۷/۷ مایگریشن Prisma** (از جمله `202612160001_finance_hardening` با `ON DELETE RESTRICT`، `CHECK >= 0`، `BIGINT` و `trainer_ledger_entries`) با موفقیت روی `gymaipro` اعمال شدند.
- **۵۵۸ ردیف داده** از دیتابیس محلی `GymAI` (PostgreSQL 18.6) به‌صورت تراکنشی به دیتابیس پروداکشن `gymaipro` (PostgreSQL 16.15) منتقل شد با برابری ۱۰۰٪ روی تمامی جداول (شامل **۳۱۸ حرکت، ۱۵۱ غذا، ۱۱ کاربر، ۱۱ پروفایل، ۱۱ کیف‌پول، ۵ مربی، ۹ مکالمه** + تنظیم خودکار تمام sequenceها).
- **راستی‌آزمایی زنده تاییدشده:**
  - `GET https://api.gymaipro.ir/api/health/ready` → `200 OK` (`{"service":"gymaipro","status":"ok","database":"ok"}`)
  - `GET https://api.gymaipro.ir/api/workouts/exercises?limit=2` → `200 OK` (`total: 318`)
  - `GET https://api.gymaipro.ir/api/nutrition/foods?limit=2` → `200 OK` (`total: 151`)
  - `GET https://api.gymaipro.ir/api/gamification/leaderboard?limit=3` → `200 OK`
  - `GET https://api.gymaipro.ir/socket.io/?EIO=4&transport=polling` → `200 OK` (`upgrades: ["websocket"]`)
  - `GET https://api.gymaipro.ir/api/docs` → `404` (Swagger در پروداکشن مسدود است)

---

## ۳. وضعیت سرویس‌های بیرونی روی سرور (`/etc/gymaipro/env`)

- **پیامک OTP (ملی‌پیامک / Payamito):** ✅ فعال و تاییدشده (`SMS_TRANSPORT=payamito`، پترن‌های `450343`، `450989`، `450988`).
- **درگاه پرداخت زیبال + الزام `Referer` شاپرک:** ✅ فعال و تاییدشده (`PAYMENTS_ENABLED=true`، IP `87.248.156.175` مجاز، `result: 100` روی `https://api.gymaipro.ir/api/payments/callback/zibal`).
  - برای رعایت الزام شاپرک مبنی بر ارسال هدر `Referer` منطبق با دامنه ثبت‌شده در اپلیکیشن‌های موبایل، بک‌اند به جای ارسال مستقیم لینک `gateway.zibal.ir/start/:trackId` به کلاینت، لینک **`https://api.gymaipro.ir/api/payments/start/:trackId`** را برمی‌گرداند؛ این صفحه HTML پس از راستی‌آزمایی `trackId` در دیتابیس، کاربر را از مبدأ `https://api.gymaipro.ir/` (با `<meta name="referrer" content="origin">` و `referrerpolicy="origin"`) به زیبال منتقل می‌کند تا مرورگر موبایل/وب همیشه هدر `Referer` معتبر ارسال کند.
- **هوش مصنوعی (AvalAI — `https://api.avalai.ir/v1`):** ✅ فعال و تست‌شده با بنچمارک واقعی فارسی روی سرور (`OPENAI_MODEL_MAP="gpt-4o-mini=gemini-2.5-flash-lite,gpt-4o=gemini-2.5-flash"`)؛ بدون نیاز به بیلد دوباره APK، چت مربی با **`gemini-2.5-flash-lite`** (\$0.10 / \$0.40) و ساخت برنامه تمرینی با **`gemini-2.5-flash`** (\$0.30 / \$2.50) اجرا می‌شوند و تغییر مدل هر لحظه صرفاً با ویرایش ۱ خط در `/etc/gymaipro/env` و `systemctl restart gymaipro-api` ممکن است.

---

## ۴. دستورات عملیاتی روزمره (Logs, Deploy, Backup & Restore)

```bash
# مشاهده وضعیت و لاگ زنده سرویس
systemctl status gymaipro-api --no-pager
journalctl -u gymaipro-api -n 100 -f

# اجرای دستی بکاپ دیتابیس gymaipro
/usr/local/sbin/backup-gymaipro-db.sh
ls -lh /var/backups/gymaipro/

# بازیابی یک بکاپ (صرفاً روی دیتابیس gymaipro)
# systemctl stop gymaipro-api
# su - postgres -c "pg_restore --clean --if-exists -d gymaipro /var/backups/gymaipro/gymaipro-YYYYMMDDTHHMMSSZ.dump"
# systemctl start gymaipro-api

# تست ایمن Nginx پیش از reload
nginx -t && systemctl reload nginx
```

> **نکته توسعه محلی:** فایل `.env` و `env.web.json` در مخزن اکنون به سرور پروداکشن (`https://api.gymaipro.ir`) متصل هستند؛ برای توسعه محلی روی `127.0.0.1:3001` همچنان از `.env.local` و اسکریپت‌های `.\scripts\run-local.ps1` استفاده کنید.
