import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/trainer_ranking/models/trainer_ranking_model.dart'
    show TrainerReview;
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TrainerReviewWidget extends StatelessWidget {
  const TrainerReviewWidget({required this.review, super.key});

  final TrainerReview review;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.neutralFill,
                  border: Border.all(color: t.border),
                ),
                child: ClipOval(
                  child: review.userAvatar != null
                      ? GymaiNetworkImage(
                          imageUrl: review.userAvatar!,
                          errorWidget: Icon(
                            LucideIcons.user,
                            color: t.textSecondary,
                            size: 18,
                          ),
                        )
                      : Icon(
                          LucideIcons.user,
                          color: t.textSecondary,
                          size: 18,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            review.userFullName ?? review.studentName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.bodyStrong.copyWith(
                              color: t.textPrimary,
                            ),
                          ),
                        ),
                        if (review.isVerifiedStudent) ...[
                          const SizedBox(width: 8),
                          Icon(
                            LucideIcons.badgeCheck,
                            color: t.success.fg,
                            size: 15,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'شاگرد',
                            style: GymTypography.metaStrong.copyWith(
                              color: t.success.fg,
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      _formatDate(review.createdAt),
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.star, color: t.warning.fg, size: 15),
                  const SizedBox(width: 4),
                  Text(
                    GymNumbers.decimal(review.rating),
                    style: GymTypography.metaStrong.copyWith(
                      color: t.textPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              review.comment,
              style: GymTypography.body.copyWith(color: t.textPrimary),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'امروز';
    } else if (difference.inDays == 1) {
      return 'دیروز';
    } else if (difference.inDays < 7) {
      return '${GymNumbers.digits(difference.inDays)} روز پیش';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '${GymNumbers.digits(weeks)} هفته پیش';
    } else if (difference.inDays < 365) {
      final months = (difference.inDays / 30).floor();
      return '${GymNumbers.digits(months)} ماه پیش';
    } else {
      final years = (difference.inDays / 365).floor();
      return '${GymNumbers.digits(years)} سال پیش';
    }
  }
}
