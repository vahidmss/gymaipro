import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/models/exercise.dart';
import 'package:gymaipro/services/exercise_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WorkoutPrBreak {
  const WorkoutPrBreak({
    required this.exerciseName,
    required this.weightKg,
    required this.reps,
    required this.est1RmKg,
  });

  final String exerciseName;
  final double weightKg;
  final int reps;
  final double est1RmKg;
}

/// شیت خلاصه و جشن پایان تمرین (قابل استفاده برای همه برنامه‌ها + تمرین آزاد).
class WorkoutFinishCelebrationSheet extends StatelessWidget {
  const WorkoutFinishCelebrationSheet({
    required this.sessionTitle,
    required this.elapsedSeconds,
    required this.completedSets,
    required this.totalSets,
    required this.completedExercises,
    required this.totalVolumeKg,
    required this.brokenPrs,
    super.key,
  });

  final String sessionTitle;
  final int elapsedSeconds;
  final int completedSets;
  final int totalSets;
  final int completedExercises;
  final double totalVolumeKg;
  final List<WorkoutPrBreak> brokenPrs;

  static Future<bool?> show(
    BuildContext context, {
    required String sessionTitle,
    required int elapsedSeconds,
    required int completedSets,
    required int totalSets,
    required int completedExercises,
    required double totalVolumeKg,
    required List<WorkoutPrBreak> brokenPrs,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WorkoutFinishCelebrationSheet(
        sessionTitle: sessionTitle,
        elapsedSeconds: elapsedSeconds,
        completedSets: completedSets,
        totalSets: totalSets,
        completedExercises: completedExercises,
        totalVolumeKg: totalVolumeKg,
        brokenPrs: brokenPrs,
      ),
    );
  }

  String _formatDuration(int totalSeconds) {
    final s = totalSeconds.clamp(0, 86400);
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final rem = s % 60;
    if (h > 0) {
      return '${TrainerConsoleFormat.digits(h)}:${TrainerConsoleFormat.digits(m.toString().padLeft(2, '0'))}:${TrainerConsoleFormat.digits(rem.toString().padLeft(2, '0'))}';
    }
    return '${TrainerConsoleFormat.digits(m.toString().padLeft(2, '0'))}:${TrainerConsoleFormat.digits(rem.toString().padLeft(2, '0'))}';
  }

  String _shareText() {
    final buf = StringBuffer()
      ..writeln('🔥 گزارش تمرین جیم‌ای‌آی‌پرو — $sessionTitle')
      ..writeln('⏱ مدت: ${_formatDuration(elapsedSeconds)}')
      ..writeln(
        '🏋️ $completedExercises حرکت · $completedSets ست · ${totalVolumeKg.round()} کیلوگرم حجم کل',
      );
    if (brokenPrs.isNotEmpty) {
      buf.writeln('🏆 ${brokenPrs.length} رکورد شخصی جدید:');
      for (final pr in brokenPrs) {
        buf.writeln(
          '  • ${pr.exerciseName}: ${pr.weightKg.toStringAsFixed(pr.weightKg % 1 == 0 ? 0 : 1)}×${pr.reps} (1RM: ${pr.est1RmKg.round()}kg)',
        );
      }
    }
    return buf.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.h),
        padding: EdgeInsets.fromLTRB(18.w, 16.h, 18.w, 20.h),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: p.accentBorder),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                ),
              ),
              SizedBox(height: 14.h),
              Row(
                children: [
                  Container(
                    width: 44.w,
                    height: 44.w,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(color: p.accentBorder),
                    ),
                    child: Icon(
                      LucideIcons.trophy,
                      color: p.accent,
                      size: 22.sp,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'خسته نباشی قهرمان! 💪',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w900,
                            color: p.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          sessionTitle,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 12.sp,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: _StatPill(
                      palette: p,
                      icon: LucideIcons.timer,
                      label: 'مدت تمرین',
                      value: _formatDuration(elapsedSeconds),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: _StatPill(
                      palette: p,
                      icon: LucideIcons.checkCircle2,
                      label: 'ست‌های ثبت‌شده',
                      value:
                          '${TrainerConsoleFormat.digits(completedSets)}/${TrainerConsoleFormat.digits(totalSets)}',
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: _StatPill(
                      palette: p,
                      icon: LucideIcons.dumbbell,
                      label: 'حجم کل',
                      value:
                          '${TrainerConsoleFormat.digits(totalVolumeKg.round())} کگ',
                    ),
                  ),
                ],
              ),
              if (brokenPrs.isNotEmpty) ...[
                SizedBox(height: 14.h),
                TrainerPanel(
                  padding: EdgeInsets.all(12.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(LucideIcons.sparkles, color: p.accent, size: 16.sp),
                          SizedBox(width: 6.w),
                          Text(
                            '${TrainerConsoleFormat.digits(brokenPrs.length)} رکورد شخصی جدید ثبت شد!',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w800,
                              color: p.accent,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      ...brokenPrs.map(
                        (pr) => Padding(
                          padding: EdgeInsets.only(bottom: 6.h),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  pr.exerciseName,
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                              TrainerStatusPill(
                                label:
                                    '1RM: ${TrainerConsoleFormat.digits(pr.est1RmKg.round())} کگ',
                                tone: TrainerTone.brand,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        unawaited(
                          Clipboard.setData(ClipboardData(text: _shareText())),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('گزارش تمرین برای اشتراک‌گذاری کپی شد'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.textPrimary,
                        side: BorderSide(color: p.border),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      icon: const Icon(LucideIcons.copy, size: 16),
                      label: const Text('کپی گزارش'),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      icon: const Icon(LucideIcons.check, size: 16),
                      label: const Text('پایان و خروج'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.palette,
    required this.icon,
    required this.label,
    required this.value,
  });

  final TrainerConsolePalette palette;
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16.sp, color: palette.accent),
          SizedBox(height: 4.h),
          Text(
            value,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13.sp,
              fontWeight: FontWeight.w900,
              color: palette.textPrimary,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 10.sp,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// شیت انتخاب سریع حرکت از کاتالوگ برای تمرین آزاد یا افزودن حرکت جدید به جلسه.
class FreeWorkoutExercisePickerSheet extends StatefulWidget {
  const FreeWorkoutExercisePickerSheet({super.key});

  static Future<Exercise?> show(BuildContext context) {
    return showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FreeWorkoutExercisePickerSheet(),
    );
  }

  @override
  State<FreeWorkoutExercisePickerSheet> createState() =>
      _FreeWorkoutExercisePickerSheetState();
}

class _FreeWorkoutExercisePickerSheetState
    extends State<FreeWorkoutExercisePickerSheet> {
  final ExerciseService _service = ExerciseService();
  final TextEditingController _searchController = TextEditingController();
  List<Exercise> _all = [];
  List<Exercise> _filtered = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_applyFilter);
    unawaited(_load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await _service.getExercises();
      if (!mounted) return;
      setState(() {
        _all = list;
        _filtered = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyFilter() {
    final q = _searchController.text.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filtered = _all;
      } else {
        _filtered = _all.where((e) {
          return e.name.toLowerCase().contains(q) ||
              e.mainMuscle.toLowerCase().contains(q) ||
              e.equipment.toLowerCase().contains(q);
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.78,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          border: Border.all(color: p.border),
        ),
        child: Column(
          children: [
            SizedBox(height: 10.h),
            Container(
              width: 38.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: p.border,
                borderRadius: BorderRadius.circular(999.r),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 8.h),
              child: Row(
                children: [
                  Icon(LucideIcons.plusCircle, color: p.accent, size: 18.sp),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      'افزودن حرکت به تمرین',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w900,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(LucideIcons.x, size: 18.sp, color: p.textSecondary),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'جستجوی حرکت، عضله یا وسیله...',
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  filled: true,
                  fillColor: p.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: BorderSide(color: p.border),
                  ),
                ),
              ),
            ),
            SizedBox(height: 8.h),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppTheme.goldColor),
                    )
                  : _filtered.isEmpty
                  ? Center(
                      child: Text(
                        'حرکتی پیدا نشد',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          color: p.textSecondary,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 20.h),
                      itemCount: _filtered.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: p.borderSubtle,
                      ),
                      itemBuilder: (context, index) {
                        final ex = _filtered[index];
                        return ListTile(
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 4.w,
                            vertical: 2.h,
                          ),
                          title: Text(
                            ex.name,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            [ex.mainMuscle, ex.equipment]
                                .where((s) => s.trim().isNotEmpty)
                                .join(' · '),
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 11.sp,
                              color: p.textSecondary,
                            ),
                          ),
                          trailing: Icon(
                            LucideIcons.plus,
                            color: p.accent,
                            size: 18.sp,
                          ),
                          onTap: () => Navigator.pop(context, ex),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// دیالوگ ثبت/ویرایش یادداشت شخصی برای هر حرکت حین تمرین.
Future<String?> showWorkoutExerciseNoteDialog(
  BuildContext context, {
  required String exerciseName,
  String? initialNote,
}) async {
  final controller = TextEditingController(text: initialNote ?? '');
  try {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: context.cardColor,
          title: Text(
            'یادداشت حرکت: $exerciseName',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 14.5.sp,
              fontWeight: FontWeight.w800,
              color: context.textColor,
            ),
          ),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'مثلاً: صندلی روی درجه ۴، تمرکز روی فاز منفی...',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('ذخیره یادداشت'),
            ),
          ],
        ),
      ),
    );
    return result;
  } finally {
    controller.dispose();
  }
}
