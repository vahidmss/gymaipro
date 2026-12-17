import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/meal_log/utils/meal_log_utils.dart';
import 'package:gymaipro/my_club/models/program_activity_filter.dart';
import 'package:gymaipro/my_club/services/program_workout_activity_service.dart';
import 'package:gymaipro/my_club/widgets/program_activity_calendar.dart';
import 'package:gymaipro/workout_log/models/workout_program_log.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// پیش‌نمایش مینیمال اجرای برنامه تمرینی: تقویم + جزئیات همان برنامه.
class ProgramWorkoutActivitySheet extends StatefulWidget {
  const ProgramWorkoutActivitySheet({
    required this.programTitle,
    required this.filter,
    required this.onOpenWorkoutLog,
    super.key,
  });

  final String programTitle;
  final ProgramActivityFilter filter;
  final VoidCallback onOpenWorkoutLog;

  static Future<void> show(
    BuildContext context, {
    required String programTitle,
    required ProgramActivityFilter filter,
    required VoidCallback onOpenWorkoutLog,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProgramWorkoutActivitySheet(
        programTitle: programTitle,
        filter: filter,
        onOpenWorkoutLog: onOpenWorkoutLog,
      ),
    );
  }

  @override
  State<ProgramWorkoutActivitySheet> createState() =>
      _ProgramWorkoutActivitySheetState();
}

class _ProgramWorkoutActivitySheetState extends State<ProgramWorkoutActivitySheet> {
  final _service = ProgramWorkoutActivityService();
  bool _loading = true;
  ProgramWorkoutActivityData? _data;
  late Jalali _focusedMonth;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    final anchor = widget.filter.validTo.isBefore(DateTime.now())
        ? widget.filter.validTo
        : DateTime.now();
    _focusedMonth = Jalali.fromDateTime(anchor);
    _focusedMonth = Jalali(_focusedMonth.year, _focusedMonth.month);
    _selectedDate = ProgramActivityFilter.dateOnly(anchor);
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _service.load(widget.filter);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
        _pickInitialSelection(data);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
    }
  }

  void _pickInitialSelection(ProgramWorkoutActivityData? data) {
    if (data == null || data.logsByDay.isEmpty) return;
    final today = ProgramActivityFilter.dateOnly(DateTime.now());
    if (widget.filter.containsDate(today) && data.logForDate(today) != null) {
      _selectedDate = today;
      return;
    }
    final latest = data.logsByDay.values
        .map((l) => ProgramActivityFilter.dateOnly(l.logDate))
        .reduce((a, b) => a.isAfter(b) ? a : b);
    _selectedDate = latest;
    _focusedMonth = Jalali.fromDateTime(latest);
    _focusedMonth = Jalali(_focusedMonth.year, _focusedMonth.month);
  }

  void _shiftMonth(int delta) {
    setState(() {
      var y = _focusedMonth.year;
      var m = _focusedMonth.month + delta;
      if (m > 12) {
        m = 1;
        y++;
      } else if (m < 1) {
        m = 12;
        y--;
      }
      _focusedMonth = Jalali(y, m);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(color: t.borderSubtle),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 10.h),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: t.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 16.h, 12.w, 8.h),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'پیش‌نمایش اجرا',
                          style: GymTypography.bodyStrong.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          widget.programTitle,
                          style: GymTypography.meta.copyWith(
                            color: t.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    icon: Icon(
                      LucideIcons.x,
                      color: t.textSecondary,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
            if (_loading)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 48.h),
                child: CircularProgressIndicator(color: t.accent),
              )
            else
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_data != null && _data!.loggedDayCount > 0)
                        Text(
                          '${GymNumbers.integer(_data!.loggedDayCount)} روز با این برنامه',
                          textAlign: TextAlign.center,
                          style: GymTypography.metaStrong
                              .copyWith(color: t.inkAccent)
                              .tabular,
                        )
                      else
                        Text(
                          'هنوز ثبتی برای این برنامه نیست',
                          textAlign: TextAlign.center,
                          style: GymTypography.meta.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      SizedBox(height: 12.h),
                      ProgramActivityCalendar(
                        focusedMonth: _focusedMonth,
                        loggedDayKeys: _data?.logsByDay.keys.toSet() ?? {},
                        validFrom: widget.filter.validFrom,
                        validTo: widget.filter.validTo,
                        selectedDate: _selectedDate,
                        onMonthShift: _shiftMonth,
                        onDaySelected: (d) => setState(() => _selectedDate = d),
                      ),
                      SizedBox(height: 16.h),
                      _buildDayDetail(context),
                      SizedBox(height: 16.h),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onOpenWorkoutLog();
                          },
                          icon: const Icon(LucideIcons.dumbbell, size: 18),
                          label: Text(
                            'رفتن به ثبت تمرین',
                            style: GymTypography.control.copyWith(
                              color: t.onAccent,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: t.accent,
                            foregroundColor: t.onAccent,
                            elevation: 0,
                            minimumSize: const Size.fromHeight(48),
                            shape: const RoundedRectangleBorder(
                              borderRadius: GymRadius.radiusSm,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayDetail(BuildContext context) {
    if (_selectedDate == null) {
      return _emptyDayMessage(context, 'یک روز را از تقویم انتخاب کنید');
    }
    if (!widget.filter.containsDate(_selectedDate!)) {
      return _emptyDayMessage(
        context,
        'این روز خارج از بازه اعتبار این برنامه است',
      );
    }

    final log = _data?.logForDate(_selectedDate!);
    if (log == null) {
      return _emptyDayMessage(
        context,
        'در این روز ثبت مربوط به این برنامه نیست',
      );
    }

    final dateLabel = MealLogUtils.getPersianFormattedDate(_selectedDate!);
    final lines = _buildExerciseLines(log);
    if (lines.isEmpty) {
      return _emptyDayMessage(context, 'داده‌ای برای این روز ثبت نشده');
    }

    final t = context.tokens;
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: t.neutralFill,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.calendarCheck, size: 16, color: t.inkAccent),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  dateLabel,
                  style: GymTypography.metaStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
              ),
              Text(
                '${GymNumbers.integer(lines.length)} تمرین',
                style: GymTypography.meta
                    .copyWith(color: t.textSecondary)
                    .tabular,
              ),
            ],
          ),
          SizedBox(height: 12.h),
          ...lines.map((line) => _ExercisePreviewRow(line: line)),
        ],
      ),
    );
  }

  Widget _emptyDayMessage(BuildContext context, String message) {
    final t = context.tokens;
    return Container(
      padding: EdgeInsets.symmetric(vertical: 28.h, horizontal: 16.w),
      alignment: Alignment.center,
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: GymTypography.meta.copyWith(color: t.textSecondary),
      ),
    );
  }

  List<_ExercisePreviewLine> _buildExerciseLines(WorkoutDailyLog log) {
    final lines = <_ExercisePreviewLine>[];
    for (final session in log.sessions) {
      for (final exercise in session.exercises) {
        if (exercise is NormalExerciseLog) {
          final summary = _summarizeSets(exercise.sets, exercise.style);
          if (summary.isEmpty) continue;
          lines.add(
            _ExercisePreviewLine(
              name: exercise.exerciseName.isNotEmpty
                  ? exercise.exerciseName
                  : (exercise.tag.isNotEmpty ? exercise.tag : 'تمرین'),
              setsSummary: summary,
            ),
          );
        } else if (exercise is SupersetExerciseLog) {
          for (final item in exercise.exercises) {
            final summary = _summarizeSets(item.sets, exercise.style);
            if (summary.isEmpty) continue;
            lines.add(
              _ExercisePreviewLine(
                name: item.exerciseName.isNotEmpty
                    ? item.exerciseName
                    : 'سوپرست',
                setsSummary: summary,
              ),
            );
          }
        }
      }
    }
    return lines;
  }

  String _summarizeSets(List<ExerciseSetLog> sets, String style) {
    final parts = <String>[];
    for (final set in sets) {
      if (!_setHasValue(set)) continue;
      if (style == 'sets_time' || style == 'time') {
        if (set.seconds != null && set.seconds! > 0) {
          parts.add('${set.seconds}ث');
        }
      } else if (set.weight != null &&
          set.weight! > 0 &&
          set.reps != null &&
          set.reps! > 0) {
        final w = set.weight! % 1 == 0
            ? set.weight!.toInt().toString()
            : set.weight.toString();
        parts.add('$w×${set.reps}');
      } else if (set.reps != null && set.reps! > 0) {
        parts.add('${set.reps}');
      } else if (set.seconds != null && set.seconds! > 0) {
        parts.add('${set.seconds}ث');
      }
    }
    return parts.join('  ');
  }

  bool _setHasValue(ExerciseSetLog set) {
    return (set.reps != null && set.reps! > 0) ||
        (set.seconds != null && set.seconds! > 0) ||
        (set.weight != null && set.weight! > 0);
  }
}

class _ExercisePreviewLine {
  const _ExercisePreviewLine({required this.name, required this.setsSummary});
  final String name;
  final String setsSummary;
}

class _ExercisePreviewRow extends StatelessWidget {
  const _ExercisePreviewRow({required this.line});
  final _ExercisePreviewLine line;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        textDirection: TextDirection.rtl,
        children: [
          Container(
            width: 6,
            height: 6,
            margin: EdgeInsets.only(top: 7.h, left: 8.w),
            decoration: BoxDecoration(
              color: t.inkAccent,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              textDirection: TextDirection.rtl,
              children: [
                Text(
                  line.name,
                  style: GymTypography.metaStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
                if (line.setsSummary.isNotEmpty) ...[
                  SizedBox(height: 2.h),
                  Text(
                    GymNumbers.digits(line.setsSummary),
                    style: GymTypography.meta
                        .copyWith(color: t.textSecondary)
                        .tabular,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
