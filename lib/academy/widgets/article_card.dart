import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/academy/models/article.dart';
import 'package:gymaipro/academy/services/article_stats_cache_service.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

class ArticleCard extends StatelessWidget {
  const ArticleCard({
    required this.article,
    this.stats,
    this.isRead = false,
    this.readCount = 0,
    this.onTap,
    super.key,
  });

  final Article article;
  final ArticleStats? stats;
  final bool isRead;
  final int readCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final likeCount = stats?.likeCount ?? 0;
    final avgRating = stats?.avgRating ?? 0.0;
    final ratingCount = stats?.ratingCount ?? 0;
    final excerpt = article.excerpt.trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap:
              onTap ??
              () => Navigator.pushNamed(
                context,
                '/article-detail',
                arguments: article,
              ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (article.featuredImageUrl != null)
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(13),
                    ),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: GymaiNetworkImage(
                        imageUrl: article.featuredImageUrl!,
                        errorWidget: ColoredBox(
                          color: t.neutralFill,
                          child: Center(
                            child: Icon(
                              LucideIcons.imageOff,
                              color: t.textTertiary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isRead) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.circleCheck,
                              size: 14,
                              color: t.inkAccent,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'مطالعه شده',
                              style: GymTypography.metaStrong.copyWith(
                                color: t.inkAccent,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        article.title,
                        style: GymTypography.bodyStrong.copyWith(
                          color: t.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (excerpt.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          excerpt,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GymTypography.meta.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.calendar,
                            size: 13,
                            color: t.textTertiary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatJalali(article.date),
                            style: GymTypography.meta.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                          if (readCount > 0) ...[
                            const SizedBox(width: 12),
                            Icon(
                              LucideIcons.eye,
                              size: 13,
                              color: t.textTertiary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _formatCount(readCount),
                              style: GymTypography.meta.copyWith(
                                color: t.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(width: 12),
                          Icon(
                            LucideIcons.heart,
                            size: 13,
                            color: t.textTertiary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatCount(likeCount),
                            style: GymTypography.meta.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                          if (ratingCount > 0) ...[
                            const SizedBox(width: 12),
                            Icon(
                              LucideIcons.star,
                              size: 13,
                              color: t.warning.fg,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              GymNumbers.decimal(avgRating),
                              style: GymTypography.meta.copyWith(
                                color: t.textSecondary,
                              ),
                            ),
                          ],
                          const Spacer(),
                          Icon(
                            LucideIcons.chevronLeft,
                            size: 16,
                            color: t.textTertiary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000) {
      return '${GymNumbers.decimal(count / 1000)}K';
    }
    return GymNumbers.integer(count);
  }

  String _formatJalali(DateTime dt) {
    final j = Jalali.fromDateTime(dt);
    final f = j.formatter;
    return GymNumbers.digits('${j.day} ${f.mN} ${j.year}');
  }
}
