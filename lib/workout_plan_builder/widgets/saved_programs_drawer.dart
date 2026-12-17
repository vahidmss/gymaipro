import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/workout_plan_builder/models/workout_program.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

class SavedProgramsDrawer extends StatelessWidget {
  const SavedProgramsDrawer({
    required this.savedPrograms,
    required this.isLoading,
    required this.onSelect,
    required this.onCreateNew,
    required this.onClose,
    super.key,
  });

  final List<WorkoutProgram> savedPrograms;
  final bool isLoading;
  final void Function(String programId) onSelect;
  final VoidCallback onCreateNew;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final drawerWidth = MediaQuery.sizeOf(context).width.clamp(280.0, 340.0);

    return GestureDetector(
      onTap: onClose,
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: GestureDetector(
            onTap: () {},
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
                              'برنامه‌های تمرینی ذخیره‌شده',
                              style: GymTypography.heading.copyWith(
                                color: t.textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: onClose,
                            tooltip: 'بستن',
                            icon: Icon(
                              LucideIcons.x,
                              size: 20,
                              color: t.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: t.borderSubtle),
                    Expanded(
                      child: isLoading
                          ? Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: t.accent,
                              ),
                            )
                          : savedPrograms.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.folderOpen,
                                      size: 32,
                                      color: t.textTertiary,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'برنامه‌ای ذخیره نشده است',
                                      textAlign: TextAlign.center,
                                      style: GymTypography.body.copyWith(
                                        color: t.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              itemCount: savedPrograms.length,
                              separatorBuilder: (_, __) => Divider(
                                height: 1,
                                color: t.borderSubtle,
                              ),
                              itemBuilder: (context, index) {
                                final program = savedPrograms[index];
                                final j = Jalali.fromDateTime(
                                  program.createdAt,
                                );
                                final dateLabel = GymNumbers.digits(
                                  '${j.day} ${j.formatter.mN} ${j.year}',
                                );
                                final now = DateTime.now();
                                final today = DateTime(
                                  now.year,
                                  now.month,
                                  now.day,
                                );
                                final created = program.createdAt;
                                final createdDay = DateTime(
                                  created.year,
                                  created.month,
                                  created.day,
                                );
                                final daysPassed = today
                                    .difference(createdDay)
                                    .inDays;
                                final remaining = 3 - daysPassed;
                                final canEdit = remaining > 0;

                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  title: Text(
                                    program.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GymTypography.bodyStrong.copyWith(
                                      color: t.textPrimary,
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          dateLabel,
                                          style: GymTypography.meta.copyWith(
                                            color: t.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          canEdit
                                              ? 'مهلت ویرایش: ${GymNumbers.digits(remaining)} روز'
                                              : 'مهلت ویرایش به پایان رسیده',
                                          style: GymTypography.meta.copyWith(
                                            color: canEdit
                                                ? t.success.fg
                                                : t.danger.fg,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  trailing: !canEdit
                                      ? Icon(
                                          LucideIcons.lock,
                                          color: t.danger.fg,
                                          size: 18,
                                        )
                                      : Icon(
                                          LucideIcons.chevronLeft,
                                          color: t.textTertiary,
                                          size: 18,
                                        ),
                                  onTap: () async {
                                    if (canEdit) {
                                      onSelect(program.id);
                                      return;
                                    }
                                    await GymDialog.show<void>(
                                      context: context,
                                      title: 'عدم دسترسی',
                                      message:
                                          'مهلت ویرایش این برنامه به پایان رسیده است و امکان ویرایش آن وجود ندارد.',
                                      primaryLabel: 'بستن',
                                    );
                                  },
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
                          onPressed: onCreateNew,
                          style: FilledButton.styleFrom(
                            backgroundColor: t.accent,
                            foregroundColor: t.onAccent,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: GymTypography.control,
                          ),
                        ),
                      ),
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
