import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Mandatory-reason confirmation modal for sensitive admin actions
/// (ban, role change, reject, delete, refund, wallet adjustment).
Future<String?> showAdminReasonDialog(
  BuildContext context, {
  required String title,
  required String description,
  required String confirmLabel,
  String hintText = 'دلیل این اقدام را بنویسید (حداقل ۳ کاراکتر)...',
  bool destructive = false,
}) async {
  final p = TrainerConsolePalette.of(context);
  final ctrl = TextEditingController();
  String? errorText;

  final result = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: destructive
                  ? p.tone(TrainerTone.danger).border
                  : p.border,
            ),
          ),
          title: Row(
            children: [
              Icon(
                destructive ? LucideIcons.shieldAlert : LucideIcons.shieldCheck,
                size: 20,
                color: destructive ? p.tone(TrainerTone.danger).fg : p.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                description,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12.5,
                  color: p.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 3,
                autofocus: true,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13,
                  color: p.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: hintText,
                  errorText: errorText,
                  filled: true,
                  fillColor: p.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(11),
                    borderSide: BorderSide(color: p.border),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'انصراف',
                style: TextStyle(fontFamily: AppTheme.fontFamily),
              ),
            ),
            FilledButton(
              onPressed: () {
                final text = ctrl.text.trim();
                if (text.length < 3) {
                  setModalState(
                    () => errorText = 'لطفاً حداقل ۳ کاراکتر توضیح ثبت کنید',
                  );
                  return;
                }
                Navigator.pop(ctx, text);
              },
              style: FilledButton.styleFrom(
                backgroundColor:
                    destructive ? p.tone(TrainerTone.danger).fg : p.accent,
                foregroundColor: destructive ? Colors.white : p.onAccent,
              ),
              child: Text(
                confirmLabel,
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  ctrl.dispose();
  return result;
}

/// Type-to-Confirm safety guard for high-blast-radius operations
/// (Maintenance Mode, Force Update, Broadcast to All Users, Promote to Admin).
Future<bool> showAdminTypeToConfirmDialog(
  BuildContext context, {
  required String title,
  required String description,
  required String keyword,
  required String confirmLabel,
}) async {
  final p = TrainerConsolePalette.of(context);
  final ctrl = TextEditingController();
  var matches = false;

  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: p.tone(TrainerTone.danger).border),
          ),
          title: Row(
            children: [
              Icon(
                LucideIcons.triangleAlert,
                size: 20,
                color: p.tone(TrainerTone.danger).fg,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                description,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12.5,
                  color: p.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: p.tone(TrainerTone.danger).bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.tone(TrainerTone.danger).border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    'برای ادامه، دقیقاً عبارت «$keyword» را در کادر زیر تایپ کنید:',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.tone(TrainerTone.danger).fg,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                autofocus: true,
                onChanged: (v) {
                  final next = v.trim() == keyword;
                  if (next != matches) setModalState(() => matches = next);
                },
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: keyword,
                  filled: true,
                  fillColor: p.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(
                'انصراف',
                style: TextStyle(fontFamily: AppTheme.fontFamily),
              ),
            ),
            FilledButton(
              onPressed: matches ? () => Navigator.pop(ctx, true) : null,
              style: FilledButton.styleFrom(
                backgroundColor: p.tone(TrainerTone.danger).fg,
                foregroundColor: Colors.white,
              ),
              child: Text(
                confirmLabel,
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  ctrl.dispose();
  return ok == true;
}
