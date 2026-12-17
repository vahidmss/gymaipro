import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/product_experience/active_program_catalog_service.dart';
import 'package:gymaipro/features/product_experience/product_copy.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// What the user chose after we blocked a duplicate program request.
enum WorkoutProgramExistingAction {
  modify,
  today,
  programs,
  buildNew,
  dismiss,
}

/// Shown when the athlete already has a Coach AI workout program.
Future<WorkoutProgramExistingAction?> showWorkoutProgramExistingGuideSheet(
  BuildContext context, {
  required ActiveProgramOption? activeAiProgram,
  required int aiProgramCount,
}) {
  return showModalBottomSheet<WorkoutProgramExistingAction>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => WorkoutProgramExistingGuideSheet(
      activeAiProgram: activeAiProgram,
      aiProgramCount: aiProgramCount,
    ),
  );
}

class WorkoutProgramExistingGuideSheet extends StatelessWidget {
  const WorkoutProgramExistingGuideSheet({
    required this.activeAiProgram,
    required this.aiProgramCount,
    super.key,
  });

  final ActiveProgramOption? activeAiProgram;
  final int aiProgramCount;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final title = activeAiProgram?.title;
    final body = title != null && title.isNotEmpty
        ? 'برنامه «$title» برای شما آماده است. می‌توانید همین برنامه را اصلاح کنید، تمرین امروز را ببینید یا در صورت نیاز برنامه جدیدی بسازید.'
        : 'برنامه مربی هوشمند شما آماده است. می‌توانید آن را اصلاح کنید، تمرین امروز را ببینید یا در صورت نیاز برنامه جدیدی بسازید.';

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
                      LucideIcons.circleCheck,
                      color: t.inkAccent,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  ProductCopy.existingAiProgramTitle,
                  textAlign: TextAlign.center,
                  style: GymTypography.heading.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: GymTypography.body.copyWith(color: t.textSecondary),
                ),
                if (aiProgramCount > 1) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${GymNumbers.digits(aiProgramCount)} برنامه هوشمند دارید و می‌توانید بین آن‌ها جابه‌جا شوید.',
                    textAlign: TextAlign.center,
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
                  ),
                ],
                const SizedBox(height: 20),
                _GuideActionTile(
                  icon: LucideIcons.pencil,
                  title: ProductCopy.modifyProgramTitle,
                  subtitle: ProductCopy.existingAiProgramModifyHint,
                  emphasized: true,
                  onTap: () => _pop(context, WorkoutProgramExistingAction.modify),
                ),
                const SizedBox(height: 10),
                _GuideActionTile(
                  icon: LucideIcons.calendarDays,
                  title: ProductCopy.goToTodayWorkout,
                  subtitle: ProductCopy.existingAiProgramTodayHint,
                  onTap: () => _pop(context, WorkoutProgramExistingAction.today),
                ),
                const SizedBox(height: 10),
                _GuideActionTile(
                  icon: LucideIcons.layoutList,
                  title: ProductCopy.existingAiProgramProgramsCta,
                  subtitle: ProductCopy.existingAiProgramProgramsHint,
                  onTap: () =>
                      _pop(context, WorkoutProgramExistingAction.programs),
                ),
                const SizedBox(height: 14),
                TextButton(
                  onPressed: () =>
                      _pop(context, WorkoutProgramExistingAction.buildNew),
                  style: TextButton.styleFrom(
                    foregroundColor: t.textSecondary,
                    textStyle: GymTypography.control,
                  ),
                  child: Text(ProductCopy.existingAiProgramBuildNewCta),
                ),
                TextButton(
                  onPressed: () =>
                      _pop(context, WorkoutProgramExistingAction.dismiss),
                  style: TextButton.styleFrom(
                    foregroundColor: t.textSecondary,
                    textStyle: GymTypography.control,
                  ),
                  child: const Text('بستن'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _pop(BuildContext context, WorkoutProgramExistingAction action) {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(action);
  }
}

class _GuideActionTile extends StatelessWidget {
  const _GuideActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.emphasized = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Material(
      color: emphasized ? t.accentSoft : t.neutralFill,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: emphasized ? t.accentBorder : t.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: emphasized ? t.accent : t.surface,
                  border: Border.all(
                    color: emphasized ? t.accent : t.border,
                  ),
                ),
                child: Icon(
                  icon,
                  color: emphasized ? t.onAccent : t.inkAccent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GymTypography.bodyStrong.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.chevronLeft,
                size: 18,
                color: t.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
