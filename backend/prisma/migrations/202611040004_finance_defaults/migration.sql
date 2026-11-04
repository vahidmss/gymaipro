-- Preserve the single existing sellable product and the existing fallback policy.
INSERT INTO "finance_settings" ("id", "kind", "key", "data", "isActive", "createdAt", "updatedAt")
SELECT 'finance-default-coach-pro', 'plan', 'coach_pro',
  '{"plan_id":"coach_pro","title":"برنامه مربی هوشمند","description":"برنامه تمرینی شخصی و همراهی مربی هوشمند","price_rial":990000,"validity_days":33,"features":["ساخت برنامه تمرینی شخصی","گفتگو و اصلاح برنامه","تمرین لایو و بازبینی"]}'::jsonb,
  true, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
WHERE NOT EXISTS (SELECT 1 FROM "finance_settings" WHERE "kind" = 'plan' AND "key" = 'coach_pro');
INSERT INTO "finance_settings" ("id", "kind", "key", "data", "isActive", "createdAt", "updatedAt")
SELECT 'finance-default-commission', 'commission', 'default',
  '{"commission_percentage":0,"hold_days":3,"edit_window_days":3}'::jsonb,
  true, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
WHERE NOT EXISTS (SELECT 1 FROM "finance_settings" WHERE "kind" = 'commission' AND "key" = 'default');
CREATE UNIQUE INDEX "finance_one_active_setting" ON "finance_settings"("kind", "key") WHERE "isActive" = true;
