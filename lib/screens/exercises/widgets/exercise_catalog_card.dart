import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/models/exercise.dart';
import 'package:gymaipro/models/exercise_display_labels.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ExerciseCatalogCard extends StatelessWidget {
  const ExerciseCatalogCard({
    required this.exercise,
    required this.onTap,
    required this.onFavorite,
    required this.onLike,
    super.key,
  });

  final Exercise exercise;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  final VoidCallback onLike;

  static Color difficultyColor(String difficulty) {
    switch (ExerciseDisplayLabels.difficultyLabel(difficulty)) {
      case 'مبتدی':
        return GymTokens.light.success.fg;
      case 'پیشرفته':
      case 'حرفه‌ای':
        return GymTokens.light.danger.fg;
      default:
        return GymTokens.light.warning.fg;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final imageUrl = exercise.imageUrl.trim();
    final muscleLabel = exercise.mainMuscle.isNotEmpty
        ? ExerciseDisplayLabels.muscle(exercise.mainMuscle)
        : '';
    final difficultyLabel = ExerciseDisplayLabels.difficultyLabel(
      exercise.difficulty,
    );
    final minutes = (exercise.estimatedDuration / 60).clamp(1, 999).round();

    final metaParts = <String>[
      if (muscleLabel.isNotEmpty) muscleLabel,
      if (difficultyLabel.isNotEmpty) difficultyLabel,
    ];

    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 10,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(13),
                  ),
                  child: imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          key: ValueKey(imageUrl),
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          fadeInDuration: const Duration(milliseconds: 120),
                          fadeOutDuration: Duration.zero,
                          memCacheWidth: 360,
                          memCacheHeight: 240,
                          placeholder: (_, __) => const _ImagePlaceholder(),
                          errorWidget: (_, __, ___) =>
                              const _ImagePlaceholder(),
                        )
                      : const _ImagePlaceholder(),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercise.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GymTypography.bodyStrong.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                      if (metaParts.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          metaParts.join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GymTypography.meta.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.clock,
                            size: 13,
                            color: t.textTertiary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            GymNumbers.digits('$minutes دقیقه'),
                            style: GymTypography.meta.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          _CardIconButton(
                            tooltip: exercise.isFavorite
                                ? 'حذف از علاقه‌مندی‌ها'
                                : 'افزودن به علاقه‌مندی‌ها',
                            icon: exercise.isFavorite
                                ? LucideIcons.bookmark
                                : LucideIcons.bookmarkPlus,
                            color: exercise.isFavorite
                                ? t.inkAccent
                                : t.textSecondary,
                            onTap: onFavorite,
                          ),
                          const SizedBox(width: 4),
                          _LikeButton(
                            isLiked: exercise.isLikedByUser,
                            likes: exercise.likes,
                            onTap: onLike,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardIconButton extends StatelessWidget {
  const _CardIconButton({
    required this.icon,
    required this.color,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(icon, color: color, size: 15),
        ),
      ),
    );
  }
}

class _LikeButton extends StatelessWidget {
  const _LikeButton({
    required this.isLiked,
    required this.likes,
    required this.onTap,
  });

  final bool isLiked;
  final int likes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = isLiked ? t.danger.fg : t.textSecondary;

    return Tooltip(
      message: isLiked ? 'حذف پسند' : 'پسندیدن',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.heart, size: 15, color: color),
              if (likes > 0) ...[
                const SizedBox(width: 3),
                Text(
                  GymNumbers.digits('$likes'),
                  style: GymTypography.meta.copyWith(color: color),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ColoredBox(
      color: t.neutralFill,
      child: Center(
        child: Icon(
          LucideIcons.dumbbell,
          color: t.textTertiary,
          size: 32,
        ),
      ),
    );
  }
}
