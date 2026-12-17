import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// Widget برای نمایش زنجیره فعالیت (Streak Calendar)
class StreakCalendarWidget extends StatelessWidget {
  const StreakCalendarWidget({
    required this.streakDates,
    required this.currentStreak,
    required this.longestStreak,
    super.key,
  });

  final List<DateTime> streakDates;
  final int currentStreak;
  final int longestStreak;

  static const List<String> _persianMonthNames = [
    '',
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      padding: GymSpacing.card,
      margin: const EdgeInsets.only(bottom: GymSpacing.md),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.flame, size: 18, color: t.warning.fg),
              const SizedBox(width: GymSpacing.sm),
              Text(
                'زنجیره فعالیت',
                style: GymTypography.heading.copyWith(color: t.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.md),
          _buildChainVisualization(t),
          const SizedBox(height: GymSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.trophy, size: 15, color: t.inkAccent),
              const SizedBox(width: 6),
              Text(
                'رکورد زنجیره: ',
                style: GymTypography.meta.copyWith(color: t.textSecondary),
              ),
              Text(
                '${GymNumbers.integer(longestStreak)} روز متوالی',
                style: GymTypography.metaStrong.tabular.copyWith(
                  color: t.inkAccent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChainVisualization(GymTokens t) {
    final streakSet = <int>{};
    for (final d in streakDates) {
      streakSet.add(DateTime(d.year, d.month, d.day).millisecondsSinceEpoch);
    }

    final monthsToShow = _getStreakMonths();

    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: GymSpacing.md,
        horizontal: GymSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: t.neutralFill,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final entry in monthsToShow) ...[
            if (monthsToShow.indexOf(entry) > 0)
              const SizedBox(height: GymSpacing.lg),
            _buildSingleMonthCalendar(
              t,
              year: entry.$1,
              month: entry.$2,
              streakSet: streakSet,
            ),
          ],
        ],
      ),
    );
  }

  List<(int year, int month)> _getStreakMonths() {
    if (streakDates.isEmpty) {
      final now = DateTime.now();
      final j = Jalali.fromDateTime(now);
      return [(j.year, j.month)];
    }
    final set = <(int, int)>{};
    for (final d in streakDates) {
      final j = Jalali.fromDateTime(d);
      set.add((j.year, j.month));
    }
    final list = set.toList()
      ..sort((a, b) {
        if (a.$1 != b.$1) return a.$1.compareTo(b.$1);
        return a.$2.compareTo(b.$2);
      });
    return list;
  }

  int _getJalaliDaysInMonth(int year, int month) {
    if (month <= 6) return 31;
    if (month <= 11) return 30;
    return Jalali(year).isLeapYear() ? 30 : 29;
  }

  Widget _buildSingleMonthCalendar(
    GymTokens t, {
    required int year,
    required int month,
    required Set<int> streakSet,
  }) {
    final daysInMonth = _getJalaliDaysInMonth(year, month);
    final firstDay = Jalali(year, month);
    final firstWeekday = firstDay.weekDay;
    final emptyBoxes = firstWeekday - 1;
    final totalCells = emptyBoxes + daysInMonth;
    final weeks = (totalCells / 7).ceil();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${_persianMonthNames[month]} ${GymNumbers.digits(year)}',
          style: GymTypography.bodyStrong.tabular.copyWith(
            color: t.textPrimary,
          ),
        ),
        const SizedBox(height: GymSpacing.md),
        _buildStreakWeekdayHeaders(t),
        const SizedBox(height: GymSpacing.xs + 2),
        ...List.generate(
          weeks,
          (weekIndex) => _buildStreakWeekRow(
            t,
            weekIndex,
            emptyBoxes,
            daysInMonth,
            year,
            month,
            streakSet,
          ),
        ),
      ],
    );
  }

  Widget _buildStreakWeekdayHeaders(GymTokens t) {
    const weekdays = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
    return Row(
      children: weekdays
          .map(
            (day) => Expanded(
              child: Center(
                child: Text(
                  day,
                  style: GymTypography.metaStrong.copyWith(
                    color: t.textSecondary,
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildStreakWeekRow(
    GymTokens t,
    int weekIndex,
    int emptyBoxes,
    int daysInMonth,
    int year,
    int month,
    Set<int> streakSet,
  ) {
    final startCell = weekIndex * 7;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: List.generate(7, (dayIndex) {
          final cellIndex = startCell + dayIndex;
          final dayNumber = cellIndex - emptyBoxes + 1;
          if (dayNumber < 1 || dayNumber > daysInMonth) {
            return const Expanded(child: SizedBox(height: 38));
          }
          final persianDate = Jalali(year, month, dayNumber);
          final gregorianDate = persianDate.toGregorian().toDateTime();
          final dateKey = DateTime(
            gregorianDate.year,
            gregorianDate.month,
            gregorianDate.day,
          );
          final isStreak = streakSet.contains(dateKey.millisecondsSinceEpoch);
          final now = DateTime.now();
          final isTodayAndStreak =
              isStreak &&
              now.year == gregorianDate.year &&
              now.month == gregorianDate.month &&
              now.day == gregorianDate.day;
          bool connectLeft = false;
          bool connectRight = false;
          if (isStreak) {
            if (dayIndex > 0 && dayNumber > 1) {
              final leftPersian = Jalali(year, month, dayNumber - 1);
              final leftGreg = leftPersian.toGregorian().toDateTime();
              final leftKey = DateTime(
                leftGreg.year,
                leftGreg.month,
                leftGreg.day,
              );
              connectLeft = streakSet.contains(leftKey.millisecondsSinceEpoch);
            }
            if (dayIndex < 6 && dayNumber < daysInMonth) {
              final rightPersian = Jalali(year, month, dayNumber + 1);
              final rightGreg = rightPersian.toGregorian().toDateTime();
              final rightKey = DateTime(
                rightGreg.year,
                rightGreg.month,
                rightGreg.day,
              );
              connectRight =
                  streakSet.contains(rightKey.millisecondsSinceEpoch);
            }
          }

          return Expanded(
            child: _buildStreakDayCell(
              t,
              dayNumber: dayNumber,
              isStreak: isStreak,
              isTodayAndStreak: isTodayAndStreak,
              connectLeft: connectLeft,
              connectRight: connectRight,
            ),
          );
        }),
      ),
    );
  }

  Widget _buildStreakDayCell(
    GymTokens t, {
    required int dayNumber,
    required bool isStreak,
    required bool isTodayAndStreak,
    required bool connectLeft,
    required bool connectRight,
  }) {
    const double radius = 10;
    final borderRadius = BorderRadius.horizontal(
      left: Radius.circular(isStreak && !connectLeft ? radius : 4),
      right: Radius.circular(isStreak && !connectRight ? radius : 4),
    );

    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isStreak ? 0.5 : 1.5,
        vertical: 1.5,
      ),
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isStreak ? t.accent : Colors.transparent,
        borderRadius: borderRadius,
        border: isTodayAndStreak
            ? Border.all(color: t.textPrimary, width: 1.5)
            : null,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isStreak)
              Icon(LucideIcons.flame, size: 11, color: t.onAccent),
            Text(
              GymNumbers.digits(dayNumber),
              style: GymTypography.meta.tabular.copyWith(
                fontWeight: isStreak ? GymWeights.bold : GymWeights.regular,
                color: isStreak ? t.onAccent : t.textPrimary,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
