import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Flat token-based modal dialog for GymAI Pro.
class GymDialog extends StatelessWidget {
  const new({
    required this.title,
    this.message,
    this.content,
    this.icon,
    this.accentColor,
    this.primaryLabel,
    this.onPrimary,
    this.cancelLabel,
    this.onCancel,
    this.actions,
    this.showCloseButton = false,
    this.maxWidth,
    super.key,
  });

  final String title;
  final String? message;
  final Widget? content;
  final IconData? icon;
  final Color? accentColor;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? cancelLabel;
  final VoidCallback? onCancel;
  final List<Widget>? actions;
  final bool showCloseButton;
  final double? maxWidth;

  /// Presents a flat, accessible [GymDialog] with reduced-motion-safe entrance.
  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    String? message,
    Widget? content,
    IconData? icon,
    Color? accentColor,
    String? primaryLabel,
    VoidCallback? onPrimary,
    String? cancelLabel,
    VoidCallback? onCancel,
    List<Widget>? actions,
    bool barrierDismissible = true,
    bool showCloseButton = false,
    double? maxWidth,
  }) {
    final tokens = context.tokens;
    final duration = GymMotion.durationOf(context, GymMotion.standardDuration);
    final dismissLabel = MaterialLocalizations.of(
      context,
    ).modalBarrierDismissLabel;

    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: dismissLabel,
      barrierColor: Colors.black.withValues(alpha: tokens.isDark ? 0.68 : 0.45),
      transitionDuration: duration,
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        if (GymMotion.reduceMotion(context)) {
          return child;
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: GymMotion.curve,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
            child: child,
          ),
        );
      },
      pageBuilder: (context, animation, secondaryAnimation) {
        return SafeArea(
          child: Center(
            child: Padding(
              padding: GymSpacing.paddingLg,
              child: Material(
                type: MaterialType.transparency,
                child: GymDialog(
                  title: title,
                  message: message,
                  content: content,
                  icon: icon,
                  accentColor: accentColor,
                  primaryLabel: primaryLabel,
                  onPrimary: onPrimary,
                  cancelLabel: cancelLabel,
                  onCancel: onCancel,
                  actions: actions,
                  showCloseButton: showCloseButton,
                  maxWidth: maxWidth,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final screenSize = MediaQuery.sizeOf(context);
    final defaultWidth = math.min(
      screenSize.width - 32,
      screenSize.width > 600 ? 480.0 : 400.0,
    );
    final resolvedMaxWidth = math.max<double>(
      240,
      maxWidth != null
          ? math.min(screenSize.width - 32, maxWidth!)
          : defaultWidth,
    );

    final effectiveAccent = accentColor ?? t.accent;
    final effectiveOnAccent = accentColor != null
        ? (ThemeData.estimateBrightnessForColor(accentColor!) == Brightness.dark
              ? Colors.white
              : const Color(0xFF0A0906))
        : t.onAccent;
    final iconBg = accentColor != null
        ? accentColor!.withValues(alpha: 0.12)
        : t.accentSoft;
    final iconBorder = accentColor != null
        ? accentColor!.withValues(alpha: 0.28)
        : t.accentBorder;
    final iconFg = accentColor ?? t.inkAccent;

    final hasCustomActions = actions != null && actions!.isNotEmpty;
    final hasDefaultActions = primaryLabel != null || cancelLabel != null;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: resolvedMaxWidth,
        maxHeight: screenSize.height * 0.85,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: GymRadius.radiusMd,
          border: Border.all(color: t.border),
        ),
        child: ClipRRect(
          borderRadius: GymRadius.radiusMd,
          child: SingleChildScrollView(
            padding: GymSpacing.paddingXl,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (icon != null) ...<Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: iconBg,
                          borderRadius: GymRadius.radiusSm,
                          border: Border.all(color: iconBorder),
                        ),
                        child: Icon(icon, color: iconFg, size: 20),
                      ),
                      const SizedBox(width: GymSpacing.md),
                    ],
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(top: icon != null ? 6 : 0),
                        child: Text(
                          title,
                          textAlign: TextAlign.start,
                          style: GymTypography.heading.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    if (showCloseButton)
                      IconButton(
                        tooltip: 'بستن',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(
                          Icons.close_rounded,
                          color: t.textSecondary,
                          size: 20,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        padding: EdgeInsets.zero,
                      ),
                  ],
                ),
                if (message != null && message!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: GymSpacing.md),
                  Text(
                    message!,
                    textAlign: TextAlign.start,
                    style: GymTypography.body.copyWith(color: t.textSecondary),
                  ),
                ],
                if (content != null) ...<Widget>[
                  const SizedBox(height: GymSpacing.md),
                  content!,
                ],
                if (hasCustomActions) ...<Widget>[
                  const SizedBox(height: GymSpacing.xl),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: GymSpacing.sm,
                    runSpacing: GymSpacing.sm,
                    children: actions!,
                  ),
                ] else if (hasDefaultActions) ...<Widget>[
                  const SizedBox(height: GymSpacing.xl),
                  Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: GymSpacing.sm,
                    runSpacing: GymSpacing.sm,
                    children: <Widget>[
                      if (cancelLabel != null)
                        TextButton(
                          onPressed:
                              onCancel ?? () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: t.textSecondary,
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: GymSpacing.lg,
                              vertical: GymSpacing.sm,
                            ),
                            shape: const RoundedRectangleBorder(
                              borderRadius: GymRadius.radiusSm,
                            ),
                            textStyle: GymTypography.control,
                          ),
                          child: Text(cancelLabel!),
                        ),
                      if (primaryLabel != null)
                        FilledButton(
                          onPressed:
                              onPrimary ?? () => Navigator.of(context).pop(),
                          style: FilledButton.styleFrom(
                            backgroundColor: effectiveAccent,
                            foregroundColor: effectiveOnAccent,
                            elevation: 0,
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: GymSpacing.xl,
                              vertical: GymSpacing.sm,
                            ),
                            shape: const RoundedRectangleBorder(
                              borderRadius: GymRadius.radiusSm,
                            ),
                            textStyle: GymTypography.control,
                          ),
                          child: Text(primaryLabel!),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
