import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/models/food.dart';
import 'package:gymaipro/my_club/services/athlete_hub_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// شیت ساخت سریع غذای شخصی ورزشکار با ذخیره در `/athlete/hub/custom-foods`.
class QuickCustomFoodSheet extends StatefulWidget {
  const QuickCustomFoodSheet({super.key, this.initialName});

  final String? initialName;

  static Future<Food?> show(BuildContext context, {String? initialName}) {
    return showModalBottomSheet<Food>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: QuickCustomFoodSheet(initialName: initialName),
      ),
    );
  }

  @override
  State<QuickCustomFoodSheet> createState() => _QuickCustomFoodSheetState();
}

class _QuickCustomFoodSheetState extends State<QuickCustomFoodSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  final TextEditingController _calCtrl = TextEditingController();
  final TextEditingController _proCtrl = TextEditingController();
  final TextEditingController _carbCtrl = TextEditingController();
  final TextEditingController _fatCtrl = TextEditingController();
  final TextEditingController _sizeCtrl = TextEditingController(text: '100');
  String _unit = 'گرم';
  bool _saving = false;

  static const _units = [
    'گرم',
    'عدد',
    'اسکوپ',
    'پیمانه / لیوان',
    'قاشق غذاخوری',
  ];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _calCtrl.dispose();
    _proCtrl.dispose();
    _carbCtrl.dispose();
    _fatCtrl.dispose();
    _sizeCtrl.dispose();
    super.dispose();
  }

  double _num(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final created = await AthleteHubService.instance.createCustomFood(
        name: _nameCtrl.text.trim(),
        calories: _num(_calCtrl),
        protein: _num(_proCtrl),
        carbs: _num(_carbCtrl),
        fat: _num(_fatCtrl),
        servingSizeGrams: _num(_sizeCtrl).clamp(1, 5000),
        servingUnit: _unit,
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(GymErrorCopy.from(e)),
          backgroundColor: context.tokens.danger.fg,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: t.border),
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.chefHat, color: t.inkAccent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ساخت غذای شخصی جدید',
                        style: GymTypography.heading.copyWith(color: t.textPrimary),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'بستن',
                      icon: Icon(
                        LucideIcons.x,
                        size: 18,
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameCtrl,
                  style: GymTypography.body.copyWith(color: t.textPrimary),
                  decoration: _fieldDecoration(
                    t,
                    'نام غذا (مثلاً شیک پروتئین خانگی)',
                  ),
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'نام غذا را وارد کنید'
                      : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _NumField(
                        controller: _sizeCtrl,
                        label: 'مقدار مبنا (گرم)',
                        requiredPositive: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _unit,
                        dropdownColor: t.surfaceElevated,
                        style: GymTypography.body.copyWith(
                          color: t.textPrimary,
                        ),
                        decoration: _fieldDecoration(t, 'واحد نمایشی'),
                        items: _units
                            .map(
                              (u) => DropdownMenuItem(value: u, child: Text(u)),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _unit = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _NumField(
                        controller: _calCtrl,
                        label: 'انرژی (کیلوکالری)',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _NumField(
                        controller: _proCtrl,
                        label: 'پروتئین (گرم)',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _NumField(
                        controller: _carbCtrl,
                        label: 'کربوهیدرات (گرم)',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _NumField(
                        controller: _fatCtrl,
                        label: 'چربی (گرم)',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: t.accent,
                      foregroundColor: t.onAccent,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: GymTypography.control,
                    ),
                    icon: _saving
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: t.onAccent,
                            ),
                          )
                        : const Icon(LucideIcons.check, size: 17),
                    label: const Text('ذخیره و انتخاب غذا'),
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

InputDecoration _fieldDecoration(GymTokens t, String label) {
  return InputDecoration(
    labelText: label,
    labelStyle: GymTypography.meta.copyWith(color: t.textSecondary),
    filled: true,
    fillColor: t.neutralFill,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: t.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: t.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: t.accent, width: 1.5),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
  );
}

class _NumField extends StatelessWidget {
  const _NumField({
    required this.controller,
    required this.label,
    this.requiredPositive = false,
  });

  final TextEditingController controller;
  final String label;
  final bool requiredPositive;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return TextFormField(
      controller: controller,
      style: GymTypography.body.copyWith(color: t.textPrimary),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      decoration: _fieldDecoration(t, label),
      validator: (v) {
        final raw = v?.trim() ?? '';
        if (raw.isEmpty) {
          return requiredPositive ? 'الزامی' : null;
        }
        final n = double.tryParse(raw.replaceAll(',', '.'));
        if (n == null || n < 0 || (requiredPositive && n <= 0)) {
          return 'عدد نامعتبر';
        }
        return null;
      },
    );
  }
}
