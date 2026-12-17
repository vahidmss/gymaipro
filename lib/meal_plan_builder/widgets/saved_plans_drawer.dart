import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/models/meal_plan.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SavedPlansDrawerMealPlanBuilder extends StatelessWidget {
  const SavedPlansDrawerMealPlanBuilder({
    required this.savedPlans,
    required this.onSelect,
    required this.onDelete,
    required this.onNewPlan,
    required this.onClose,
    super.key,
  });

  final List<MealPlan> savedPlans;
  final void Function(MealPlan) onSelect;
  final void Function(String) onDelete;
  final VoidCallback onNewPlan;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final drawerWidth = MediaQuery.sizeOf(context).width.clamp(280.0, 340.0);

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        width: drawerWidth,
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: const BorderRadiusDirectional.horizontal(
            end: Radius.circular(20),
          ),
          border: BorderDirectional(
            end: BorderSide(color: t.border),
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 20, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'برنامه‌های ذخیره‌شده',
                        style: GymTypography.heading.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        LucideIcons.x,
                        color: t.textSecondary,
                        size: 20,
                      ),
                      onPressed: onClose,
                      tooltip: 'بستن',
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: t.borderSubtle),
              Expanded(
                child: savedPlans.isEmpty
                    ? Center(
                        child: Text(
                          'برنامه‌ای ذخیره نشده است',
                          style: GymTypography.body.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        itemCount: savedPlans.length,
                        separatorBuilder: (_, __) => Divider(
                          color: t.borderSubtle,
                          height: 1,
                        ),
                        itemBuilder: (context, idx) {
                          final plan = savedPlans[idx];
                          final dateRaw = plan.createdAt.toString();
                          final dateShort = dateRaw.length >= 10
                              ? dateRaw.substring(0, 10)
                              : dateRaw;

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            title: Text(
                              plan.planName.isEmpty
                                  ? 'بدون نام'
                                  : plan.planName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GymTypography.bodyStrong.copyWith(
                                color: t.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              'تاریخ: ${GymNumbers.digits(dateShort)}',
                              style: GymTypography.meta.copyWith(
                                color: t.textSecondary,
                              ),
                            ),
                            onTap: () => onSelect(plan),
                            trailing: IconButton(
                              icon: Icon(
                                LucideIcons.trash2,
                                color: t.danger.fg,
                                size: 18,
                              ),
                              onPressed: () => onDelete(plan.id),
                              tooltip: 'حذف',
                            ),
                          );
                        },
                      ),
              ),
              Divider(height: 1, color: t.borderSubtle),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: const Text('برنامه جدید'),
                    style: FilledButton.styleFrom(
                      backgroundColor: t.accent,
                      foregroundColor: t.onAccent,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: GymTypography.control,
                    ),
                    onPressed: onNewPlan,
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
