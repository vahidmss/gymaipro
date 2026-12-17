import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/meal_plan_builder/widgets/meal_type_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class MealTypeSelectorOverlayMealPlanBuilder extends StatelessWidget {
  const MealTypeSelectorOverlayMealPlanBuilder({
    required this.onSelectType,
    required this.onClose,
    super.key,
  });

  final void Function(String) onSelectType;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Positioned.fill(
      child: GestureDetector(
        onTap: onClose,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.55),
          child: Center(
            child: GestureDetector(
              onTap: () {},
              child: Container(
                width: 280,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: t.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: t.accentSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: t.accentBorder),
                          ),
                          child: Icon(
                            LucideIcons.utensils,
                            color: t.inkAccent,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'انتخاب نوع وعده',
                            style: GymTypography.bodyStrong.copyWith(
                              color: t.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            LucideIcons.x,
                            color: t.textSecondary,
                            size: 18,
                          ),
                          tooltip: 'بستن',
                          onPressed: onClose,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    GridView.count(
                      shrinkWrap: true,
                      crossAxisCount: 2,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 1.05,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        MealTypeCardMealPlanBuilder(
                          title: 'صبحانه',
                          icon: LucideIcons.sunrise,
                          color: t.warning.fg,
                          onTap: () => onSelectType('صبحانه'),
                        ),
                        MealTypeCardMealPlanBuilder(
                          title: 'ناهار',
                          icon: LucideIcons.sun,
                          color: t.success.fg,
                          onTap: () => onSelectType('ناهار'),
                        ),
                        MealTypeCardMealPlanBuilder(
                          title: 'شام',
                          icon: LucideIcons.moon,
                          color: t.info.fg,
                          onTap: () => onSelectType('شام'),
                        ),
                        MealTypeCardMealPlanBuilder(
                          title: 'میان‌وعده',
                          icon: LucideIcons.coffee,
                          color: t.inkAccent,
                          onTap: () => onSelectType('میان وعده'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
