import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/workout_today/presentation/cards/coach_speech_card.dart';

class MuscleCard extends StatelessWidget {
  const MuscleCard({required this.muscles, super.key});

  final List<String> muscles;

  @override
  Widget build(BuildContext context) {
    if (muscles.isEmpty) return const SizedBox.shrink();
    final t = context.tokens;

    return CoachSpeechCard(
      title: 'عضلات هدف',
      child: Text(
        muscles.take(6).join('  •  '),
        style: GymTypography.body.copyWith(color: t.textSecondary),
      ),
    );
  }
}
