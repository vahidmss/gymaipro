import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// ویجت انتخاب تاریخ تولد شمسی
class ProfileBirthDateWidget {
  static const List<String> _monthNames = [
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

  /// نمایش دیالوگ انتخاب تاریخ تولد
  static Future<void> showPersianBirthDatePicker(
    BuildContext context,
    DateTime? currentBirthDate,
    void Function(String) onDateSelected,
  ) async {
    final DateTime? birthDate = currentBirthDate;

    int? selectedYear;
    int? selectedMonth;
    int? selectedDay;

    if (birthDate != null) {
      final jalali = Jalali.fromDateTime(birthDate);
      selectedYear = jalali.year;
      selectedMonth = jalali.month;
      selectedDay = jalali.day;
    }

    final now = Jalali.now();
    final years = <int>[];
    for (int year = now.year - 100; year <= now.year; year++) {
      years.add(year);
    }
    years.sort((a, b) => b.compareTo(a));

    final days = <int>[];

    void updateDays() {
      days.clear();
      if (selectedYear != null && selectedMonth != null) {
        final daysInMonth = _getDaysInMonth(selectedYear!, selectedMonth!);
        for (int day = 1; day <= daysInMonth; day++) {
          days.add(day);
        }
        if (selectedDay != null && selectedDay! > daysInMonth) {
          selectedDay = null;
        }
      }
    }

    updateDays();

    await GymDialog.show<void>(
      context: context,
      title: 'انتخاب تاریخ تولد',
      content: StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final t = dialogContext.tokens;
          final canConfirm =
              selectedYear != null &&
              selectedMonth != null &&
              selectedDay != null;

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildDateDropdown<int>(
                dialogContext,
                'سال',
                selectedYear,
                years,
                (value) {
                  setDialogState(() {
                    selectedYear = value;
                    selectedDay = null;
                    updateDays();
                  });
                },
              ),
              const SizedBox(height: GymSpacing.md),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: t.bg,
                        borderRadius: GymRadius.radiusSm,
                        border: Border.all(
                          color: selectedMonth != null
                              ? t.accentBorder
                              : t.border,
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: selectedMonth,
                          isExpanded: true,
                          dropdownColor: t.surfaceElevated,
                          style: GymTypography.body.copyWith(
                            color: t.textPrimary,
                          ),
                          icon: Icon(
                            LucideIcons.chevronDown,
                            color: selectedMonth != null
                                ? t.inkAccent
                                : t.textSecondary,
                            size: 18,
                          ),
                          hint: Text(
                            'ماه',
                            style: GymTypography.body.copyWith(
                              color: t.textTertiary,
                            ),
                          ),
                          items: List.generate(12, (i) => i + 1).map((
                            int month,
                          ) {
                            return DropdownMenuItem<int>(
                              value: month,
                              child: Text(
                                _monthNames[month],
                                style: GymTypography.body.copyWith(
                                  color: t.textPrimary,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setDialogState(() {
                              selectedMonth = value;
                              selectedDay = null;
                              updateDays();
                            });
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: GymSpacing.md),
                  Expanded(
                    child: _buildDateDropdown<int>(
                      dialogContext,
                      'روز',
                      selectedDay,
                      days,
                      (value) {
                        setDialogState(() {
                          selectedDay = value;
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: GymSpacing.xl),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: t.textSecondary,
                          side: BorderSide(color: t.border),
                          shape: const RoundedRectangleBorder(
                            borderRadius: GymRadius.radiusSm,
                          ),
                        ),
                        child: Text(
                          'انصراف',
                          style: GymTypography.control.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: GymSpacing.md),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: FilledButton(
                        onPressed: canConfirm
                            ? () {
                                final jalali = Jalali(
                                  selectedYear!,
                                  selectedMonth!,
                                  selectedDay!,
                                );
                                final gregorian = jalali.toGregorian();
                                final dateTime = gregorian.toDateTime();
                                onDateSelected(
                                  dateTime.toIso8601String().split('T')[0],
                                );
                                Navigator.of(dialogContext).pop();
                              }
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: t.accent,
                          foregroundColor: t.onAccent,
                          elevation: 0,
                          shape: const RoundedRectangleBorder(
                            borderRadius: GymRadius.radiusSm,
                          ),
                        ),
                        child: Text(
                          'تایید',
                          style: GymTypography.control.copyWith(
                            color: t.onAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  static Widget _buildDateDropdown<T>(
    BuildContext context,
    String label,
    T? value,
    List<T> items,
    void Function(T?) onChanged,
  ) {
    final t = context.tokens;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        color: t.bg,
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

  static int _getDaysInMonth(int year, int month) {
    if (month <= 6) return 31;
    if (month <= 11) return 30;
    return Jalali(year).isLeapYear() ? 30 : 29;
  }

  /// ساخت فیلد تاریخ تولد
  static Widget buildBirthDateField(
    BuildContext context,
    Map<String, dynamic> profileData,
    VoidCallback onTap,
  ) {
    final t = context.tokens;
    String displayValue = 'تاریخ تولد انتخاب نشده';
    DateTime? birthDate;

    if (profileData['birth_date'] != null) {
      try {
        final dateStr = profileData['birth_date'].toString();
        if (dateStr.isNotEmpty && dateStr != 'null') {
          birthDate = DateTime.parse(dateStr);
          final jalali = Jalali.fromDateTime(birthDate);
          displayValue =
              '${GymNumbers.digits(jalali.day)} ${_monthNames[jalali.month]} ${GymNumbers.digits(jalali.year)}';
        }
      } catch (_) {}
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: GymSpacing.md + 2),
      child: Material(
        color: t.bg,
        borderRadius: GymRadius.radiusSm,
        child: InkWell(
          onTap: onTap,
          borderRadius: GymRadius.radiusSm,
          child: Container(
            padding: const EdgeInsets.all(GymSpacing.md + 2),
            decoration: BoxDecoration(
              borderRadius: GymRadius.radiusSm,
              border: Border.all(color: t.border),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.calendar, color: t.textSecondary, size: 20),
                const SizedBox(width: GymSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تاریخ تولد',
                        style: GymTypography.meta.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        displayValue,
                        style: GymTypography.body.tabular.copyWith(
                          fontWeight: birthDate != null
                              ? GymWeights.bold
                              : GymWeights.regular,
                          color: birthDate != null
                              ? t.textPrimary
                              : t.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.pencil, color: t.inkAccent, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
