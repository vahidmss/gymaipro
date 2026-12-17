import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WeightWidgets {
  static String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date).inDays;

      if (difference == 0) {
        return 'امروز';
      } else if (difference == 1) {
        return 'دیروز';
      } else if (difference < 7) {
        return '${GymNumbers.integer(difference)} روز پیش';
      } else {
        return GymNumbers.digits('${date.day}/${date.month}/${date.year}');
      }
    } catch (_) {
      return GymNumbers.digits(dateString);
    }
  }

  static void showWeightGuidanceDialog(
    BuildContext context,
    FutureOr<void> Function(String) onWeightSubmitted,
  ) {
    final weightController = TextEditingController();

    GymDialog.show<void>(
      context: context,
      title: 'ثبت وزن جدید',
      content: Builder(
        builder: (dialogContext) {
          final t = dialogContext.tokens;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'وزن فعلی خود را به کیلوگرم وارد کنید:',
                style: GymTypography.body.copyWith(color: t.textSecondary),
              ),
              const SizedBox(height: GymSpacing.lg),
              TextField(
                controller: weightController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: GymTypography.body.tabular.copyWith(
                  color: t.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'مثال: ${GymNumbers.decimal(75.5)}',
                  hintStyle: GymTypography.body.tabular.copyWith(
                    color: t.textTertiary,
                  ),
                  suffixText: 'کیلوگرم',
                  suffixStyle: GymTypography.meta.copyWith(
                    color: t.textSecondary,
                  ),
                  filled: true,
                  fillColor: t.bg,
                  prefixIcon: Icon(
                    LucideIcons.scale,
                    color: t.textSecondary,
                    size: 20,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: GymRadius.radiusSm,
                    borderSide: BorderSide(color: t.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: GymRadius.radiusSm,
                    borderSide: BorderSide(color: t.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: GymRadius.radiusSm,
                    borderSide: BorderSide(color: t.accent, width: 1.5),
                  ),
                ),
              ),
            ],
          );
        },
      ),
      cancelLabel: 'انصراف',
      primaryLabel: 'ثبت',
      onPrimary: () {
        final weight = weightController.text.trim();
        if (weight.isEmpty) return;
        Navigator.of(context, rootNavigator: true).maybePop();
        unawaited(Future.sync(() => onWeightSubmitted(weight)));
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        weightController.dispose();
      });
    });
  }

  static void showWeightHistoryDialog(
    BuildContext context,
    List<Map<String, dynamic>> weightHistory,
  ) {
    GymDialog.show<void>(
      context: context,
      title: 'تاریخچه وزن',
      content: Builder(
        builder: (dialogContext) {
          final t = dialogContext.tokens;
          return SizedBox(
            width: double.maxFinite,
            height: 300,
            child: weightHistory.isEmpty
                ? Center(
                    child: Text(
                      'هنوز وزنی ثبت نشده است',
                      style: GymTypography.body.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: weightHistory.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: GymSpacing.sm),
                    itemBuilder: (context, index) {
                      final record = weightHistory[index];
                      final rawWeight = double.tryParse(
                        record['weight']?.toString() ?? '',
                      );
                      final weightText = rawWeight != null
                          ? GymNumbers.kg(rawWeight)
                          : '${GymNumbers.digits(record['weight']?.toString() ?? '—')} کیلوگرم';
                      final date = record['recorded_at']?.toString() ?? '';

                      return Container(
                        padding: const EdgeInsets.all(GymSpacing.md),
                        decoration: BoxDecoration(
                          color: t.bg,
                          borderRadius: GymRadius.radiusSm,
                          border: Border.all(color: t.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: t.accentSoft,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: t.accentBorder),
                              ),
                              child: Text(
                                GymNumbers.integer(index + 1),
                                style: GymTypography.metaStrong.tabular
                                    .copyWith(color: t.inkAccent),
                              ),
                            ),
                            const SizedBox(width: GymSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    weightText,
                                    style: GymTypography.bodyStrong.tabular
                                        .copyWith(color: t.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _formatDate(date),
                                    style: GymTypography.meta.tabular.copyWith(
                                      color: t.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              LucideIcons.trendingUp,
                              color: t.inkAccent,
                              size: 18,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          );
        },
      ),
      primaryLabel: 'بستن',
    );
  }
}
