import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// ویجت یکپارچه برای نمایش وضعیت خالی در بخش باشگاه من
class UnifiedEmptyState extends StatelessWidget {
  const UnifiedEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    super.key,
    this.actionText,
    this.onAction,
    this.actionIcon,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionText;
  final VoidCallback? onAction;
  final IconData? actionIcon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(28.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: GymRadius.radiusLg,
                border: Border.all(color: t.accentBorder),
              ),
              child: Icon(icon, size: 28, color: t.inkAccent),
            ),
            SizedBox(height: 18.h),
            Text(
              title,
              style: GymTypography.heading.copyWith(color: t.textPrimary),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 8.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w),
              child: Text(
                subtitle,
                style: GymTypography.body.copyWith(color: t.textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
            if (actionText != null && onAction != null) ...[
              SizedBox(height: 22.h),
              FilledButton.icon(
                onPressed: onAction,
                icon: Icon(actionIcon ?? LucideIcons.plus, size: 18),
                label: Text(
                  actionText!,
                  style: GymTypography.control.copyWith(color: t.onAccent),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: t.accent,
                  foregroundColor: t.onAccent,
                  elevation: 0,
                  minimumSize: const Size(0, 48),
                  padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
                  shape: const RoundedRectangleBorder(
                    borderRadius: GymRadius.radiusMd,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

