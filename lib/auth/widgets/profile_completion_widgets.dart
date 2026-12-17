import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// ظرف تخت و بدون قاب اضافی برای مراحل تکمیل پروفایل.
class ProfileCardWrapper extends StatelessWidget {
  const ProfileCardWrapper({
    required this.child,
    this.padding,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.translucent,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const BouncingScrollPhysics(),
        padding: padding ??
            EdgeInsets.fromLTRB(
              GymSpacing.xxl,
              GymSpacing.lg,
              GymSpacing.xxl,
              GymSpacing.xxl + keyboardHeight,
            ),
        child: ReadingColumn(
          maxWidth: 440,
          child: child,
        ),
      ),
    );
  }
}

/// ردیف تک‌لایهٔ انتخاب جنسیت بر پایهٔ توکن‌های طراحی.
class GenderOption extends StatelessWidget {
  const GenderOption({
    required this.value,
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
    super.key,
  });

  final String value;
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final duration = GymMotion.durationOf(context, GymMotion.interactive);
    final curve = GymMotion.curveOf(context);

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: GymRadius.radiusMd,
          child: AnimatedContainer(
            duration: duration,
            curve: curve,
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(
              horizontal: GymSpacing.lg,
              vertical: GymSpacing.lg,
            ),
            decoration: BoxDecoration(
              color: isSelected ? t.accentSoft : t.surface,
              borderRadius: GymRadius.radiusMd,
              border: Border.all(
                color: isSelected ? t.accentBorder : t.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: duration,
                  curve: curve,
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected ? t.surface : t.neutralFill,
                    borderRadius: GymRadius.radiusSm,
                    border: Border.all(
                      color: isSelected ? t.accentBorder : t.borderSubtle,
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: isSelected ? t.inkAccent : t.textSecondary,
                  ),
                ),
                const SizedBox(width: GymSpacing.lg),
                Expanded(
                  child: Text(
                    label,
                    style: (isSelected
                            ? GymTypography.heading
                            : GymTypography.bodyStrong)
                        .copyWith(
                          color: isSelected ? t.inkAccent : t.textPrimary,
                        ),
                  ),
                ),
                AnimatedScale(
                  scale: isSelected ? 1.0 : 0.0,
                  duration: duration,
                  curve: curve,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: t.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.check,
                      color: t.onAccent,
                      size: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// منوی کشویی تاریخ بر پایهٔ توکن‌های طراحی.
class DateDropdown<T> extends StatelessWidget {
  const DateDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    super.key,
  });

  final String label;
  final T? value;
  final List<T> items;
  final void Function(T?) onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(
          color: value != null ? t.accentBorder : t.border,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          dropdownColor: t.surfaceElevated,
          style: GymTypography.body.tabular.copyWith(color: t.textPrimary),
          icon: Icon(
            LucideIcons.chevronDown,
            color: value != null ? t.inkAccent : t.textSecondary,
            size: 18,
          ),
          hint: Text(
            label,
            style: GymTypography.body.copyWith(color: t.textTertiary),
          ),
          items: items.map((T item) {
            return DropdownMenuItem<T>(
              value: item,
              child: Text(
                GymNumbers.digits(item.toString()),
                style: GymTypography.body.tabular.copyWith(
                  color: t.textPrimary,
                ),
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// منوی کشویی ماه‌های شمسی.
class MonthDropdown extends StatelessWidget {
  const MonthDropdown({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final int? value;
  final void Function(int?) onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(
          color: value != null ? t.accentBorder : t.border,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: value,
          isExpanded: true,
          dropdownColor: t.surfaceElevated,
          style: GymTypography.body.copyWith(color: t.textPrimary),
          icon: Icon(
            LucideIcons.chevronDown,
            color: value != null ? t.inkAccent : t.textSecondary,
            size: 18,
          ),
          hint: Text(
            'ماه',
            style: GymTypography.body.copyWith(color: t.textTertiary),
          ),
          items: List.generate(12, (i) => i + 1).map((int month) {
            return DropdownMenuItem<int>(
              value: month,
              child: Text(
                _persianMonthNames[month],
                style: GymTypography.body.copyWith(color: t.textPrimary),
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

// ─── انتخاب تاریخ تولد به سبک چرخ ───

const List<String> _persianMonthNames = [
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

int _daysInJalaliMonth(int year, int month) {
  if (month <= 6) return 31;
  if (month <= 11) return 30;
  return Jalali(year).isLeapYear() ? 30 : 29;
}

const double _kWheelItemExtent = 48;
const int _kWheelVisibleCount = 5;

/// فیلد قابل لمس برای انتخاب تاریخ تولد — با یک لمس، شیت چرخ‌دار باز می‌شود.
class BirthDateTapField extends StatelessWidget {
  const BirthDateTapField({
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedDay,
    required this.onDateSelected,
    super.key,
  });

  final int? selectedYear;
  final int? selectedMonth;
  final int? selectedDay;
  final void Function(int year, int month, int day) onDateSelected;

  static String _formatDate(int? y, int? m, int? d) {
    if (y == null || m == null || d == null) return '';
    return '${GymNumbers.digits(d)} ${_persianMonthNames[m]} ${GymNumbers.digits(y)}';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasValue =
        selectedYear != null && selectedMonth != null && selectedDay != null;
    final label = hasValue
        ? _formatDate(selectedYear, selectedMonth, selectedDay)
        : 'انتخاب تاریخ تولد';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openBirthDateSheet(context),
        borderRadius: GymRadius.radiusSm,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(
            horizontal: GymSpacing.lg,
            vertical: 15,
          ),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: GymRadius.radiusSm,
            border: Border.all(
              color: hasValue ? t.accentBorder : t.border,
              width: hasValue ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                LucideIcons.calendar,
                size: 20,
                color: hasValue ? t.inkAccent : t.textSecondary,
              ),
              const SizedBox(width: GymSpacing.md),
              Expanded(
                child: Text(
                  label,
                  style: GymTypography.body.tabular.copyWith(
                    fontWeight: hasValue ? GymWeights.bold : GymWeights.regular,
                    color: hasValue ? t.textPrimary : t.textTertiary,
                  ),
                ),
              ),
              Icon(
                LucideIcons.chevronDown,
                size: 20,
                color: hasValue ? t.inkAccent : t.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openBirthDateSheet(BuildContext context) {
    final now = Jalali.now();
    final initialYear = selectedYear ?? now.year - 25;
    final initialMonth = selectedMonth ?? 1;
    final initialDay = selectedDay ?? 1;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _BirthDateWheelSheet(
        initialYear: initialYear,
        initialMonth: initialMonth,
        initialDay: initialDay,
        onConfirm: (y, m, d) {
          Navigator.of(ctx).pop();
          onDateSelected(y, m, d);
        },
        onCancel: () => Navigator.of(ctx).pop(),
      ),
    );
  }
}

class _BirthDateWheelSheet extends StatefulWidget {
  const _BirthDateWheelSheet({
    required this.initialYear,
    required this.initialMonth,
    required this.initialDay,
    required this.onConfirm,
    required this.onCancel,
  });

  final int initialYear;
  final int initialMonth;
  final int initialDay;
  final void Function(int year, int month, int day) onConfirm;
  final VoidCallback onCancel;

  @override
  State<_BirthDateWheelSheet> createState() => _BirthDateWheelSheetState();
}

class _BirthDateWheelSheetState extends State<_BirthDateWheelSheet> {
  late FixedExtentScrollController _yearController;
  late FixedExtentScrollController _monthController;
  late FixedExtentScrollController _dayController;

  late List<int> _years;
  static const List<int> _months = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
  late List<int> _days;

  int get _selectedYear {
    final i = _yearController.hasClients ? _yearController.selectedItem : 0;
    return _years[i.clamp(0, _years.length - 1)];
  }

  int get _selectedMonth {
    final i = _monthController.hasClients ? _monthController.selectedItem : 0;
    return _months[i.clamp(0, _months.length - 1)];
  }

  int get _selectedDay {
    final i = _dayController.hasClients ? _dayController.selectedItem : 0;
    return _days[i.clamp(0, _days.length - 1)];
  }

  @override
  void initState() {
    super.initState();
    final now = Jalali.now();
    _years = List.generate(101, (i) => now.year - 100 + i);
    _years.sort((a, b) => b.compareTo(a));

    final yearIndex = _years.indexOf(widget.initialYear);
    final monthIndex = _months.indexOf(widget.initialMonth);
    _yearController = FixedExtentScrollController(
      initialItem: yearIndex >= 0 ? yearIndex : 0,
    );
    _monthController = FixedExtentScrollController(
      initialItem: monthIndex >= 0 ? monthIndex : 0,
    );

    _days = _buildDays(widget.initialYear, widget.initialMonth);
    final dayIndex = widget.initialDay.clamp(1, _days.length) - 1;
    _dayController = FixedExtentScrollController(initialItem: dayIndex);
  }

  List<int> _buildDays(int year, int month) {
    final n = _daysInJalaliMonth(year, month);
    return List.generate(n, (i) => i + 1);
  }

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    _dayController.dispose();
    super.dispose();
  }

  void _onYearOrMonthChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final year = _selectedYear;
      final month = _selectedMonth;
      final newDays = _buildDays(year, month);
      final oldDayIndex =
          _dayController.hasClients ? _dayController.selectedItem : 0;
      final newDayIndex = (oldDayIndex + 1).clamp(1, newDays.length) - 1;
      setState(() => _days = newDays);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _dayController.hasClients &&
            _dayController.positions.isNotEmpty) {
          _dayController.jumpToItem(newDayIndex.clamp(0, _days.length - 1));
        }
      });
    });
  }

  static const double _itemExtent = _kWheelItemExtent;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(GymRadius.xl),
        ),
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: GymSpacing.md),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: t.border,
                borderRadius: GymRadius.pill,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: GymSpacing.lg,
                vertical: GymSpacing.md,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: widget.onCancel,
                    style: TextButton.styleFrom(
                      foregroundColor: t.textSecondary,
                      minimumSize: const Size(0, 44),
                    ),
                    child: Text(
                      'انصراف',
                      style: GymTypography.body.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    'تاریخ تولد',
                    style: GymTypography.heading.copyWith(color: t.textPrimary),
                  ),
                  TextButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      widget.onConfirm(
                        _selectedYear,
                        _selectedMonth,
                        _selectedDay,
                      );
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: t.inkAccent,
                      minimumSize: const Size(0, 44),
                    ),
                    child: Text(
                      'تایید',
                      style: GymTypography.control.copyWith(color: t.inkAccent),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: t.borderSubtle),
            const SizedBox(height: GymSpacing.md),
            Flexible(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: _WheelColumn<int>(
                      controller: _yearController,
                      items: _years,
                      itemExtent: _itemExtent,
                      label: 'سال',
                      formatItem: (v) => GymNumbers.digits(v),
                      onSelected: (_) => _onYearOrMonthChanged(),
                    ),
                  ),
                  Expanded(
                    child: _WheelColumn<int>(
                      controller: _monthController,
                      items: _months,
                      itemExtent: _itemExtent,
                      label: 'ماه',
                      formatItem: (m) => _persianMonthNames[m],
                      onSelected: (_) => _onYearOrMonthChanged(),
                    ),
                  ),
                  Expanded(
                    child: _WheelColumn<int>(
                      controller: _dayController,
                      items: _days,
                      itemExtent: _itemExtent,
                      label: 'روز',
                      formatItem: (d) => GymNumbers.digits(d),
                      onSelected: (_) {},
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: GymSpacing.xxl),
          ],
        ),
      ),
    );
  }
}

class _WheelColumn<T> extends StatelessWidget {
  const _WheelColumn({
    required this.controller,
    required this.items,
    required this.itemExtent,
    required this.label,
    required this.formatItem,
    this.onSelected,
  });

  final FixedExtentScrollController controller;
  final List<T> items;
  final double itemExtent;
  final String label;
  final String Function(T) formatItem;
  final void Function(T)? onSelected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: GymTypography.meta.copyWith(color: t.textSecondary),
        ),
        const SizedBox(height: GymSpacing.sm),
        SizedBox(
          height: _kWheelItemExtent * _kWheelVisibleCount,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ListWheelScrollView.useDelegate(
                controller: controller,
                itemExtent: itemExtent,
                diameterRatio: 1.4,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: onSelected != null
                    ? (i) {
                        if (i >= 0 && i < items.length) onSelected!(items[i]);
                      }
                    : null,
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: items.length,
                  builder: (context, index) {
                    final value = items[index];
                    final str = formatItem(value);
                    return Center(
                      child: Text(
                        str,
                        style: GymTypography.heading.tabular.copyWith(
                          color: t.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    );
                  },
                ),
              ),
              IgnorePointer(
                child: Container(
                  height: _kWheelItemExtent,
                  margin: const EdgeInsets.symmetric(horizontal: GymSpacing.sm),
                  decoration: BoxDecoration(
                    color: t.accentSoft.withValues(alpha: 0.35),
                    borderRadius: GymRadius.radiusSm,
                    border: Border(
                      top: BorderSide(color: t.accentBorder),
                      bottom: BorderSide(color: t.accentBorder),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// ردیف تک‌لایهٔ انتخاب سطح فعالیت بر پایهٔ توکن‌های طراحی.
class ActivityOption extends StatelessWidget {
  const ActivityOption({
    required this.value,
    required this.label,
    required this.description,
    required this.icon,
    required this.isSelected,
    required this.onTap,
    super.key,
  });

  final String value;
  final String label;
  final String description;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final duration = GymMotion.durationOf(context, GymMotion.interactive);
    final curve = GymMotion.curveOf(context);

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$label — $description',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: GymRadius.radiusMd,
          child: AnimatedContainer(
            duration: duration,
            curve: curve,
            padding: const EdgeInsets.symmetric(
              horizontal: GymSpacing.lg,
              vertical: GymSpacing.md + 2,
            ),
            decoration: BoxDecoration(
              color: isSelected ? t.accentSoft : t.surface,
              borderRadius: GymRadius.radiusMd,
              border: Border.all(
                color: isSelected ? t.accentBorder : t.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: duration,
                  curve: curve,
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected ? t.surface : t.neutralFill,
                    borderRadius: GymRadius.radiusSm,
                    border: Border.all(
                      color: isSelected ? t.accentBorder : t.borderSubtle,
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: isSelected ? t.inkAccent : t.textSecondary,
                  ),
                ),
                const SizedBox(width: GymSpacing.md + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: GymTypography.bodyStrong.copyWith(
                          color: isSelected ? t.inkAccent : t.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        description,
                        style: GymTypography.meta.tabular.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: GymSpacing.sm),
                AnimatedScale(
                  scale: isSelected ? 1.0 : 0.0,
                  duration: duration,
                  curve: curve,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: t.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.check,
                      color: t.onAccent,
                      size: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
