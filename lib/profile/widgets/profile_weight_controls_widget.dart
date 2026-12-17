import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ProfileWeightControlsWidget extends StatelessWidget {
  const ProfileWeightControlsWidget({
    required this.onAddWeightPressed,
    required this.onWeightHistoryPressed,
    super.key,
  });

  final VoidCallback onAddWeightPressed;
  final VoidCallback onWeightHistoryPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Padding(
      padding: const EdgeInsets.only(bottom: GymSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 44,
              child: FilledButton.icon(
                onPressed: onAddWeightPressed,
                style: FilledButton.styleFrom(
                  backgroundColor: t.accent,
                  foregroundColor: t.onAccent,
                  elevation: 0,
                  shape: const RoundedRectangleBorder(
                    borderRadius: GymRadius.radiusSm,
                  ),
                ),
                icon: Icon(LucideIcons.plus, size: 16, color: t.onAccent),
                label: Text(
                  'ثبت وزن',
                  style: GymTypography.metaStrong.copyWith(color: t.onAccent),
                ),
              ),
            ),
          ),
          const SizedBox(width: GymSpacing.sm),
          Expanded(
            child: SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                onPressed: onWeightHistoryPressed,
                style: OutlinedButton.styleFrom(
                  foregroundColor: t.textPrimary,
                  backgroundColor: t.neutralFill,
                  side: BorderSide(color: t.border),
                  shape: const RoundedRectangleBorder(
                    borderRadius: GymRadius.radiusSm,
                  ),
                ),
                icon: Icon(LucideIcons.history, size: 16, color: t.inkAccent),
                label: Text(
                  'تاریخچه',
                  style: GymTypography.metaStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
