import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/product_experience/product_copy.dart';
import 'package:gymaipro/features/product_experience/product_experience_formatter.dart';
import 'package:gymaipro/features/workout_today/domain/workout_today_domain_model.dart';
import 'package:gymaipro/features/workout_today/presentation/cards/coach_speech_card.dart';

class ExerciseTimelineCard extends StatelessWidget {
  const ExerciseTimelineCard({required this.exercises, super.key});

  final List<WorkoutTodayExercise> exercises;

  @override
  Widget build(BuildContext context) {
    if (exercises.isEmpty) return const SizedBox.shrink();
    final t = context.tokens;

    return CoachSpeechCard(
      title: ProductCopy.exerciseTimeline,
      child: Column(
        children: <Widget>[
          for (var i = 0; i < exercises.length; i++) ...<Widget>[
            _ExerciseTimelineRow(exercise: exercises[i], index: i),
            if (i < exercises.length - 1)
              Divider(
                height: 16,
                thickness: 1,
                color: t.borderSubtle,
              ),
          ],
        ],
      ),
    );
  }
}

class _ExerciseTimelineRow extends StatelessWidget {
  const _ExerciseTimelineRow({
    required this.exercise,
    required this.index,
  });

  final WorkoutTodayExercise exercise;
  final int index;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = ProductExperienceFormatter.displayExerciseName(
      name: exercise.name,
      primaryMuscle: exercise.primaryMuscle,
      orderIndex: index,
    );
    final meta = ProductExperienceFormatter.timelineSubtitle(exercise);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 24,
          child: Text(
            '${index + 1}',
            style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
          ),
        ),
        GymSpacing.gapXs,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
              ),
              if (meta.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
