import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/models/meal_plan.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SupplementCardMealPlanBuilder extends StatelessWidget {
  const SupplementCardMealPlanBuilder({
    required this.supplement,
    required this.itemIdx,
    required this.theme,
    required this.onDelete,
    super.key,
  });

  final SupplementEntry supplement;
  final int itemIdx;
  final ThemeData theme;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDrug = supplement.supplementType == 'دارو';
    final tone = isDrug ? t.danger : t.info;

    return Padding(
      key: ValueKey('supplement_${supplement.id}_$itemIdx'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: tone.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: tone.border),
                  ),
                  child: Icon(
                    isDrug ? LucideIcons.heartPulse : LucideIcons.pill,
                    color: tone.fg,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        supplement.name,
                        style: GymTypography.bodyStrong.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                      if (supplement.amount != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          GymNumbers.digits(
                            '${supplement.amount!.toStringAsFixed(0)} ${supplement.unit ?? ''}'.trim(),
                          ),
                          style: GymTypography.meta.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'حذف',
                  icon: Icon(
                    LucideIcons.trash2,
                    color: t.danger.fg,
                    size: 18,
                  ),
                  onPressed: onDelete,
                ),
              ],
            ),
            if (supplement.protein != null || supplement.carbs != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: t.neutralFill,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.borderSubtle),
                ),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    if (supplement.protein != null)
                      Text(
                        'پروتئین: ${GymNumbers.digits(supplement.protein!.toStringAsFixed(1))} گرم',
                        style: GymTypography.metaStrong.copyWith(
                          color: t.success.fg,
                        ),
                      ),
                    if (supplement.carbs != null)
                      Text(
                        'کربوهیدرات: ${GymNumbers.digits(supplement.carbs!.toStringAsFixed(1))} گرم',
                        style: GymTypography.metaStrong.copyWith(
                          color: t.info.fg,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if ((supplement.time != null && supplement.time!.isNotEmpty) ||
                (supplement.note != null && supplement.note!.isNotEmpty)) ...[
              const SizedBox(height: 12),
              Divider(height: 1, color: t.borderSubtle),
              const SizedBox(height: 10),
              if (supplement.time != null && supplement.time!.isNotEmpty)
                Row(
                  children: [
                    Icon(LucideIcons.clock, color: t.textSecondary, size: 15),
                    const SizedBox(width: 8),
                    Text(
                      'زمان مصرف: ${supplement.time!}',
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              if (supplement.note != null && supplement.note!.isNotEmpty) ...[
                if (supplement.time != null && supplement.time!.isNotEmpty)
                  const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        LucideIcons.fileText,
                        color: t.textSecondary,
                        size: 15,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        supplement.note!,
                        style: GymTypography.meta.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
