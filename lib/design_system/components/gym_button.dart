import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

enum GymButtonVariant { primary, secondary, ghost, danger }

enum GymButtonSize { regular, compact }

/// GymAI flat token-based button with variants, loading, and disabled states.
class GymButton extends StatelessWidget {
  const new({
    required this.label,
    required this.onPressed,
    this.variant = GymButtonVariant.primary,
    this.size = GymButtonSize.regular,
    this.fullWidth = false,
    this.loading = false,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final GymButtonVariant variant;
  final GymButtonSize size;
  final bool fullWidth;
  final bool loading;
  final IconData? icon;

  bool get _isDisabled => onPressed == null;
  bool get _canTap => onPressed != null && !loading;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final height = size == GymButtonSize.compact ? 44.0 : 48.0;
    final horizontal = size == GymButtonSize.compact
        ? GymSpacing.lg
        : GymSpacing.xl;
    final radius = size == GymButtonSize.compact
        ? GymRadius.radiusSm
        : GymRadius.radiusMd;
    final bg = _backgroundColor(t);
    final fg = _foregroundColor(t);
    final border = _border(t);

    final child = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: GymSpacing.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.control.copyWith(color: fg),
                ),
              ),
            ],
          );

    final button = Material(
      color: bg,
      borderRadius: radius,
      child: InkWell(
        onTap: _canTap ? onPressed : null,
        borderRadius: radius,
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: horizontal),
          alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: radius, border: border),
          child: child,
        ),
      ),
    );

    if (fullWidth) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }

  Color _backgroundColor(GymTokens t) {
    if (_isDisabled) {
      return variant == GymButtonVariant.ghost
          ? Colors.transparent
          : t.neutralFill;
    }
    return switch (variant) {
      GymButtonVariant.primary => t.accent,
      GymButtonVariant.secondary => t.surface,
      GymButtonVariant.ghost => Colors.transparent,
      GymButtonVariant.danger => t.danger.bg,
    };
  }

  Color _foregroundColor(GymTokens t) {
    if (_isDisabled) return t.textDisabled;
    return switch (variant) {
      GymButtonVariant.primary => t.onAccent,
      GymButtonVariant.secondary => t.textPrimary,
      GymButtonVariant.ghost => t.inkAccent,
      GymButtonVariant.danger => t.danger.fg,
    };
  }

  Border? _border(GymTokens t) {
    if (_isDisabled) {
      return variant == GymButtonVariant.ghost
          ? null
          : Border.all(color: t.borderSubtle);
    }
    return switch (variant) {
      GymButtonVariant.secondary => Border.all(color: t.border),
      GymButtonVariant.danger => Border.all(color: t.danger.border),
      GymButtonVariant.primary || GymButtonVariant.ghost => null,
    };
  }
}
