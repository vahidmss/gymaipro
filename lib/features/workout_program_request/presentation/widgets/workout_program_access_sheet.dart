import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/coach/presentation/widgets/coach_plan_purchase_sheet.dart';
import 'package:gymaipro/features/workout_program_request/application/workout_program_token_service.dart';
import 'package:gymaipro/payment/models/coach_plan_catalog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// شیت خرید وقتی کاربر بدون دسترسی فعال روی ساخت برنامه می‌زند.
Future<bool?> showWorkoutProgramAccessSheet(
  BuildContext context, {
  required WorkoutProgramAccess access,
  bool openProgramBuilderOnSuccess = true,
  String? returnTarget,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => WorkoutProgramAccessSheet(
      access: access,
      openProgramBuilderOnSuccess: openProgramBuilderOnSuccess,
      returnTarget: returnTarget,
    ),
  );
}

class WorkoutProgramAccessSheet extends StatelessWidget {
  const WorkoutProgramAccessSheet({
    required this.access,
    this.openProgramBuilderOnSuccess = true,
    this.returnTarget,
    super.key,
  });

  final WorkoutProgramAccess access;
  final bool openProgramBuilderOnSuccess;
  final String? returnTarget;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: t.border)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: t.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.accentSoft,
                      border: Border.all(color: t.accentBorder),
                    ),
                    child: Icon(
                      LucideIcons.clipboardList,
                      color: t.inkAccent,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'فعال‌سازی برنامه تمرینی هوشمند',
                  textAlign: TextAlign.center,
                  style: GymTypography.heading.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  access.message ?? CoachPlanCatalog.productDescription,
                  textAlign: TextAlign.center,
                  style: GymTypography.body.copyWith(color: t.textSecondary),
                ),
                const SizedBox(height: 20),
                Text(
                  'امکانات این بسته',
                  style: GymTypography.bodyStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                ...CoachPlanCatalog.productFeatures.map(
                  (b) => _BenefitRow(text: b),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: t.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: t.accentBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.calendarDays,
                        size: 18,
                        color: t.inkAccent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${GymNumbers.digits(CoachPlanCatalog.defaultValidityDays)} روز دسترسی کامل و قابل ویرایش به برنامه اختصاصی شما.',
                          style: GymTypography.meta.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () async {
                      await HapticFeedback.selectionClick();
                      final purchased = await showCoachPlanPurchaseSheet(
                        context,
                        currentPlan: access.plan,
                        openProgramBuilderOnSuccess:
                            openProgramBuilderOnSuccess,
                        returnTarget: returnTarget,
                      );
                      if (!context.mounted) return;
                      Navigator.of(context).pop(purchased ?? false);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: t.accent,
                      foregroundColor: t.onAccent,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: GymTypography.control,
                    ),
                    child: const Text('خرید برنامه'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  style: TextButton.styleFrom(
                    foregroundColor: t.textSecondary,
                    textStyle: GymTypography.control,
                  ),
                  child: const Text('بعداً'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.check, size: 17, color: t.inkAccent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: GymTypography.meta.copyWith(color: t.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
