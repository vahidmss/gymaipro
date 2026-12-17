import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

class GoldButton extends StatelessWidget {
  const new({
    required this.text,
    required this.onPressed,
    this.loading = false,
    super.key,
  });

  final String text;
  final VoidCallback onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 350),
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 52),
          backgroundColor: t.accent,
          foregroundColor: t.onAccent,
          disabledBackgroundColor: t.accent.withValues(alpha: 0.72),
          disabledForegroundColor: t.onAccent,
          shape: const RoundedRectangleBorder(borderRadius: GymRadius.radiusMd),
          elevation: 0,
          shadowColor: Colors.transparent,
          textStyle: GymTypography.control,
        ),
        child: loading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  color: t.onAccent,
                  strokeWidth: 2,
                ),
              )
            : Text(
                text,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.control.copyWith(color: t.onAccent),
              ),
      ),
    );
  }
}
