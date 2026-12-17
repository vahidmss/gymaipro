import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Shown for unknown routes or when required navigation arguments are missing.
class RouteNotFoundScreen extends StatelessWidget {
  const RouteNotFoundScreen({
    this.title = 'صفحه پیدا نشد',
    this.message = 'این مسیر در دسترس نیست. لطفاً به صفحه قبل بازگردید.',
    super.key,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final canPop = Navigator.of(context).canPop();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          systemOverlayStyle: context.systemOverlayStyle,
          backgroundColor: t.bg,
          foregroundColor: t.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: canPop
              ? IconButton(
                  icon: Icon(LucideIcons.arrowRight, color: t.textPrimary),
                  onPressed: () => Navigator.of(context).pop(),
                )
              : null,
        ),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: ReadingColumn(
                maxWidth: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.circleAlert,
                      size: 40,
                      color: t.textSecondary,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: GymTypography.heading.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: GymTypography.body.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: () {
                          if (canPop) {
                            Navigator.of(context).pop();
                          } else {
                            unawaited(
                              Navigator.of(context).pushNamedAndRemoveUntil(
                                '/main',
                                (route) => false,
                              ),
                            );
                          }
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: t.accent,
                          foregroundColor: t.onAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          canPop ? 'بازگشت' : 'رفتن به خانه',
                          style: GymTypography.control,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
