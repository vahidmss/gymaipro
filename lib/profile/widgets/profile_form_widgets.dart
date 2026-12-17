import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ProfileFormWidgets {
  static String _getDisplayName(String value) {
    switch (value) {
      case 'male':
        return 'مرد';
      case 'female':
        return 'زن';
      case 'other':
        return 'سایر';
      case 'sedentary':
        return 'بی‌تحرک';
      case 'light':
        return 'کم';
      case 'moderate':
        return 'متوسط';
      case 'active':
        return 'فعال';
      case 'very_active':
        return 'خیلی فعال';
      default:
        return value;
    }
  }

  static InputDecoration _fieldDecoration(
    GymTokens t, {
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: GymTypography.meta.copyWith(color: t.textSecondary),
      floatingLabelStyle: GymTypography.metaStrong.copyWith(color: t.inkAccent),
      prefixIcon: Icon(icon, color: t.textSecondary, size: 20),
      filled: true,
      fillColor: t.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: GymRadius.radiusSm,
        borderSide: BorderSide(color: t.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: GymRadius.radiusSm,
        borderSide: BorderSide(color: t.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: GymRadius.radiusSm,
        borderSide: BorderSide(color: t.accent, width: 1.5),
      ),
    );
  }

  static Widget buildFormSection(String title, List<Widget> children) {
    return Builder(
      builder: (context) {
        final t = context.tokens;
        return Container(
          margin: const EdgeInsets.symmetric(
            horizontal: GymSpacing.lg,
            vertical: GymSpacing.sm,
          ),
          padding: const EdgeInsets.fromLTRB(
            GymSpacing.lg,
            GymSpacing.lg,
            GymSpacing.lg,
            GymSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: GymRadius.radiusMd,
            border: Border.all(color: t.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GymTypography.heading.copyWith(color: t.textPrimary),
              ),
              const SizedBox(height: GymSpacing.lg),
              ...children,
            ],
          ),
        );
      },
    );
  }

  static Widget buildTextField(
    String key,
    String label,
    IconData icon,
    Map<String, dynamic> profileData,
    void Function(String) onChanged,
  ) {
    return Builder(
      builder: (context) {
        final t = context.tokens;
        return Padding(
          padding: const EdgeInsets.only(bottom: GymSpacing.md + 2),
          child: TextFormField(
            initialValue: profileData[key]?.toString() ?? '',
            onChanged: onChanged,
            style: GymTypography.body.copyWith(color: t.textPrimary),
            decoration: _fieldDecoration(t, label: label, icon: icon),
          ),
        );
      },
    );
  }

  static Widget buildTextArea(
    String key,
    String label,
    IconData icon,
    Map<String, dynamic> profileData,
    void Function(String) onChanged,
  ) {
    return Builder(
      builder: (context) {
        final t = context.tokens;
        return Padding(
          padding: const EdgeInsets.only(bottom: GymSpacing.md + 2),
          child: TextFormField(
            initialValue: profileData[key]?.toString() ?? '',
            onChanged: onChanged,
            maxLines: 3,
            style: GymTypography.body.copyWith(color: t.textPrimary),
            decoration: _fieldDecoration(t, label: label, icon: icon),
          ),
        );
      },
    );
  }

  static Widget buildNumberField(
    String key,
    String label,
    IconData icon,
    Map<String, dynamic> profileData,
    void Function(String) onChanged,
  ) {
    return Builder(
      builder: (context) {
        final t = context.tokens;
        return Padding(
          padding: const EdgeInsets.only(bottom: GymSpacing.md + 2),
          child: TextFormField(
            initialValue: profileData[key]?.toString() ?? '',
            onChanged: (value) {
              final cleanValue = value.replaceAll(RegExp('[^0-9.]'), '');
              onChanged(cleanValue);
            },
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: GymTypography.body.tabular.copyWith(color: t.textPrimary),
            decoration: _fieldDecoration(t, label: label, icon: icon),
          ),
        );
      },
    );
  }

  static Widget buildDropdownField(
    String key,
    String label,
    IconData icon,
    List<String> options,
    Map<String, dynamic> profileData,
    void Function(String?) onChanged,
  ) {
    final currentValue = profileData[key]?.toString() ?? '';
    final validOptions = options.where((option) => option.isNotEmpty).toList();

    return Builder(
      builder: (context) {
        final t = context.tokens;
        return Padding(
          padding: const EdgeInsets.only(bottom: GymSpacing.md + 2),
          child: DropdownButtonFormField<String>(
            initialValue: validOptions.contains(currentValue)
                ? currentValue
                : null,
            onChanged: onChanged,
            style: GymTypography.body.copyWith(color: t.textPrimary),
            dropdownColor: t.surfaceElevated,
            decoration: _fieldDecoration(t, label: label, icon: icon),
            items: validOptions.map((String option) {
              return DropdownMenuItem<String>(
                value: option,
                child: Text(
                  _getDisplayName(option),
                  style: GymTypography.body.copyWith(color: t.textPrimary),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  static Widget buildWeightField(
    String key,
    String label,
    IconData icon,
    Map<String, dynamic> profileData,
    VoidCallback onTap,
  ) {
    double? weightValue;

    if (profileData[key] != null && profileData[key].toString().isNotEmpty) {
      weightValue = double.tryParse(profileData[key].toString());
    }

    if (weightValue == null && profileData['latest_weight'] != null) {
      weightValue = double.tryParse(profileData['latest_weight'].toString());
    }

    final displayValue = weightValue != null
        ? GymNumbers.kg(weightValue)
        : 'ثبت نشده';

    return Builder(
      builder: (context) {
        final t = context.tokens;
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
                    Icon(icon, color: t.textSecondary, size: 20),
                    const SizedBox(width: GymSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: GymTypography.meta.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            displayValue,
                            style: GymTypography.body.tabular.copyWith(
                              fontWeight: weightValue != null
                                  ? GymWeights.bold
                                  : GymWeights.regular,
                              color: weightValue != null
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
      },
    );
  }

  static Widget buildMultiSelectField(
    String key,
    String label,
    IconData icon,
    List<String> options,
    Map<String, dynamic> profileData,
    void Function(List<String>) onChanged,
  ) {
    return _MultiSelectField(
      fieldKey: key,
      label: label,
      icon: icon,
      options: options,
      profileData: profileData,
      onChanged: onChanged,
    );
  }
}

class _MultiSelectField extends StatefulWidget {
  const _MultiSelectField({
    required this.fieldKey,
    required this.label,
    required this.icon,
    required this.options,
    required this.profileData,
    required this.onChanged,
  });

  final String fieldKey;
  final String label;
  final IconData icon;
  final List<String> options;
  final Map<String, dynamic> profileData;
  final void Function(List<String>) onChanged;

  @override
  State<_MultiSelectField> createState() => _MultiSelectFieldState();
}

class _MultiSelectFieldState extends State<_MultiSelectField> {
  late List<String> currentValues;

  @override
  void initState() {
    super.initState();
    _initializeValues();
  }

  void _initializeValues() {
    currentValues = [];
    if (widget.profileData[widget.fieldKey] != null) {
      if (widget.profileData[widget.fieldKey] is List) {
        currentValues = List<String>.from(
          widget.profileData[widget.fieldKey] as Iterable<dynamic>,
        );
      } else if (widget.profileData[widget.fieldKey] is String) {
        currentValues = [widget.profileData[widget.fieldKey] as String];
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final validOptions = widget.options
        .where((option) => option.isNotEmpty)
        .toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: GymSpacing.md + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label,
            style: GymTypography.meta.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: GymSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: GymSpacing.md,
              vertical: GymSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: t.bg,
              borderRadius: GymRadius.radiusSm,
              border: Border.all(color: t.border),
            ),
            child: Column(
              children: validOptions.map((option) {
                final isSelected = currentValues.contains(option);
                return CheckboxListTile(
                  title: Text(
                    option,
                    style: GymTypography.body.copyWith(color: t.textPrimary),
                  ),
                  value: isSelected,
                  onChanged: (bool? value) {
                    setState(() {
                      if (value ?? false) {
                        if (!currentValues.contains(option)) {
                          currentValues.add(option);
                        }
                      } else {
                        currentValues.remove(option);
                      }
                    });

                    widget.profileData[widget.fieldKey] = List<String>.from(
                      currentValues,
                    );
                    widget.onChanged(List<String>.from(currentValues));
                  },
                  activeColor: t.accent,
                  checkColor: t.onAccent,
                  contentPadding: EdgeInsets.zero,
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
