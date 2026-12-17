import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_chip.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/features/product_experience/product_copy.dart';
import 'package:gymaipro/features/workout_today/presentation/cards/coach_speech_card.dart';
import 'package:gymaipro/features/workout_today/state/workout_today_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class QuickActionsCard extends StatelessWidget {
  const QuickActionsCard({
    required this.actions,
    required this.onActionTap,
    super.key,
  });

  final List<WorkoutTodayQuickAction> actions;
  final ValueChanged<WorkoutTodayQuickAction> onActionTap;

  IconData _iconFor(String id) {
    switch (id) {
      case 'form':
        return LucideIcons.video;
      case 'recovery':
        return LucideIcons.heartPulse;
      case 'replace_exercise':
      case 'replace':
      case 'modify_workout':
        return LucideIcons.slidersHorizontal;
      default:
        return LucideIcons.messageSquare;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();

    return CoachSpeechCard(
      title: ProductCopy.quickActions,
      child: Wrap(
        spacing: GymSpacing.sm,
        runSpacing: GymSpacing.sm,
        children: actions
            .map(
              (action) => GymChip(
                label: ProductCopy.defaultQuickChipLabel(
                  action.id,
                  action.label,
                ),
                icon: _iconFor(action.id),
                variant: GymChipVariant.outline,
                onTap: () => onActionTap(action),
              ),
            )
            .toList(growable: false),
      ),
    );
  }
}
