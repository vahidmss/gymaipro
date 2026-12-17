import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/meal_log/models/food_log.dart';
import 'package:gymaipro/meal_log/utils/meal_log_utils.dart';
import 'package:gymaipro/my_club/models/program_activity_filter.dart';
import 'package:gymaipro/my_club/services/program_meal_activity_service.dart';
import 'package:gymaipro/my_club/widgets/program_activity_calendar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// پیش‌نمایش ثبت غذا برای همان برنامه رژیمی.
class ProgramMealActivitySheet extends StatefulWidget {
  const ProgramMealActivitySheet({
    required this.planTitle,
    required this.filter,
    required this.onOpenMealLog,
    super.key,
  });

  final String planTitle;
  final ProgramActivityFilter filter;
  final VoidCallback onOpenMealLog;

  static Future<void> show(
    BuildContext context, {
    required String planTitle,
    required ProgramActivityFilter filter,
    required VoidCallback onOpenMealLog,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProgramMealActivitySheet(
        planTitle: planTitle,
        filter: filter,
        onOpenMealLog: onOpenMealLog,
      ),
    );
  }

  @override
  State<ProgramMealActivitySheet> createState() => _ProgramMealActivitySheetState();
}

class _ProgramMealActivitySheetState extends State<ProgramMealActivitySheet> {
  final _service = ProgramMealActivityService();
  bool _loading = true;
  ProgramMealActivityData? _data;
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

  void _pickInitialSelection(ProgramMealActivityData? data) {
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
                          'پیش‌نمایش تغذیه',
                          style: GymTypography.bodyStrong.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          widget.planTitle,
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
                            widget.onOpenMealLog();
                          },
                          icon: const Icon(LucideIcons.utensils, size: 18),
                          label: Text(
                            'رفتن به ثبت تغذیه',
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

    final meals = _mealsForPlan(log);
    if (meals.isEmpty) {
      return _emptyDayMessage(context, 'غذایی از این برنامه ثبت نشده');
    }

    final t = context.tokens;
    final dateLabel = MealLogUtils.getPersianFormattedDate(_selectedDate!);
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
                '${GymNumbers.integer(meals.length)} وعده',
                style: GymTypography.meta
                    .copyWith(color: t.textSecondary)
                    .tabular,
              ),
            ],
          ),
          SizedBox(height: 12.h),
          ...meals.map((m) => _MealPreviewRow(meal: m)),
        ],
      ),
    );
  }

  List<_MealPreviewLine> _mealsForPlan(FoodLog log) {
    final planId = widget.filter.programId;
    final lines = <_MealPreviewLine>[];
    for (final meal in log.meals) {
      final planFoods =
          meal.foods.where((f) => f.mealPlanId == planId).toList();
      if (planFoods.isEmpty) continue;
      lines.add(
        _MealPreviewLine(
          title: meal.title,
          detail: '${GymNumbers.integer(planFoods.length)} مورد ثبت شده',
        ),
      );
    }
    return lines;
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
}

class _MealPreviewLine {
  const _MealPreviewLine({required this.title, required this.detail});
  final String title;
  final String detail;
}

class _MealPreviewRow extends StatelessWidget {
  const _MealPreviewRow({required this.meal});
  final _MealPreviewLine meal;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Icon(
            MealLogUtils.getMealIcon(meal.title),
            size: 16,
            color: t.inkAccent,
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              textDirection: TextDirection.rtl,
              children: [
                Text(
                  meal.title,
                  style: GymTypography.metaStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
                Text(
                  meal.detail,
                  style: GymTypography.meta
                      .copyWith(color: t.textSecondary)
                      .tabular,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
