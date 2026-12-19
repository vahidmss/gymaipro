import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Athlete-facing Weekly Check-In submission & Trainer Feedback viewer.
/// Closes the P0 gap where trainers could review check-ins but athletes had no UI
/// to submit them or read their trainer's feedback.
class AthleteCheckInSheet extends StatefulWidget {
  const AthleteCheckInSheet({
    required this.trainerId,
    required this.trainerName,
    super.key,
  });

  final String trainerId;
  final String trainerName;

  static Future<void> show(
    BuildContext context, {
    required String trainerId,
    required String trainerName,
  }) {
    final t = context.tokens;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: t.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => AthleteCheckInSheet(
        trainerId: trainerId,
        trainerName: trainerName,
      ),
    );
  }

  @override
  State<AthleteCheckInSheet> createState() => _AthleteCheckInSheetState();
}

class _AthleteCheckInSheetState extends State<AthleteCheckInSheet> {
  final TextEditingController _weightCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  int _sleep = 4;
  int _energy = 4;
  int _soreness = 2;
  int _adherence = 85;
  bool _submitting = false;
  bool _loadingHistory = true;
  String? _submitError;
  List<TrainerCheckInModel> _history = <TrainerCheckInModel>[];

  @override
  void initState() {
    super.initState();
    unawaited(_loadHistory());
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _normalizeNumber(String raw) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final buf = StringBuffer();
    for (final code in raw.trim().runes) {
      final ch = String.fromCharCode(code);
      final fi = fa.indexOf(ch);
      if (fi >= 0) {
        buf.write(fi);
      } else {
        final ai = ar.indexOf(ch);
        if (ai >= 0) {
          buf.write(ai);
        } else if (ch == '،' || ch == ',' || ch == '٫') {
          buf.write('.');
        } else {
          buf.write(ch);
        }
      }
    }
    return buf.toString();
  }

  Future<void> _loadHistory() async {
    try {
      final items = await TrainerConsoleService.instance.getMyCheckIns(
        trainerId: widget.trainerId,
      );
      if (!mounted) return;
      setState(() {
        _history = items;
        _loadingHistory = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingHistory = false);
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final rawW = _normalizeNumber(_weightCtrl.text);
    final weight = rawW.isEmpty ? null : double.tryParse(rawW);
    if (rawW.isNotEmpty && (weight == null || weight < 20 || weight > 350)) {
      setState(() => _submitError = 'وزن واردشده معتبر نیست (بین ۲۰ تا ۳۵۰ کیلوگرم)');
      return;
    }

    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      await TrainerConsoleService.instance.submitCheckInAsAthlete(
        trainerId: widget.trainerId,
        weightKg: weight,
        sleepQuality: _sleep,
        energyLevel: _energy,
        sorenessLevel: _soreness,
        adherenceScore: _adherence,
        notes: _notesCtrl.text.trim(),
      );
      if (!mounted) return;
      _weightCtrl.clear();
      _notesCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'چک‌این هفتگی با موفقیت برای مربی ارسال شد',
            textDirection: TextDirection.rtl,
          ),
        ),
      );
      setState(() => _submitting = false);
      await _loadHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = GymErrorCopy.from(e);
      });
    }
  }

  Widget _buildRatingRow(
    String label,
    int value,
    ValueChanged<int> onChanged,
  ) {
    final t = context.tokens;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: GymTypography.metaStrong.copyWith(color: t.textPrimary),
          ),
        ),
        for (var i = 1; i <= 5; i++)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ChoiceChip(
              label: Text(
                GymNumbers.integer(i),
                style: GymTypography.metaStrong.copyWith(
                  color: value == i ? t.onAccent : t.textSecondary,
                ),
              ),
              selected: value == i,
              selectedColor: t.accent,
              backgroundColor: t.surfaceElevated,
              onSelected: (_) => onChanged(i),
              visualDensity: VisualDensity.compact,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: t.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(LucideIcons.clipboardCheck, color: t.inkAccent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'چک‌این هفتگی برای ${widget.trainerName}',
                      style: GymTypography.heading.copyWith(
                        color: t.textPrimary,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, color: t.textSecondary, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _weightCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  color: t.textPrimary,
                ),
                decoration: InputDecoration(
                  labelText: 'وزن فعلی (کیلوگرم - اختیاری)',
                  hintText: 'مثلاً ۷۴.۵',
                  filled: true,
                  fillColor: t.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: GymRadius.radiusSm,
                    borderSide: BorderSide(color: t.border),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildRatingRow('کیفیت خواب', _sleep, (v) => setState(() => _sleep = v)),
              const SizedBox(height: 6),
              _buildRatingRow('سطح انرژی', _energy, (v) => setState(() => _energy = v)),
              const SizedBox(height: 6),
              _buildRatingRow(
                'کوفتگی عضلات',
                _soreness,
                (v) => setState(() => _soreness = v),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'پایبندی به برنامه این هفته',
                      style: GymTypography.metaStrong.copyWith(color: t.textPrimary),
                    ),
                  ),
                  Text(
                    '${GymNumbers.integer(_adherence)}٪',
                    style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
                  ),
                ],
              ),
              Slider(
                value: _adherence.toDouble(),
                min: 0,
                max: 100,
                divisions: 20,
                activeColor: t.accent,
                onChanged: (v) => setState(() => _adherence = v.round()),
              ),
              TextField(
                controller: _notesCtrl,
                minLines: 2,
                maxLines: 4,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  color: t.textPrimary,
                ),
                decoration: InputDecoration(
                  labelText: 'گزارش و نکات هفته برای مربی',
                  hintText: 'حس تمرین، درد یا محدودیت، اشتها یا سوال‌های این هفته...',
                  filled: true,
                  fillColor: t.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: GymRadius.radiusSm,
                    borderSide: BorderSide(color: t.border),
                  ),
                ),
              ),
              if (_submitError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _submitError!,
                  style: GymTypography.meta.copyWith(color: t.danger.fg),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: t.accent,
                  foregroundColor: t.onAccent,
                  minimumSize: const Size.fromHeight(46),
                  shape: const RoundedRectangleBorder(
                    borderRadius: GymRadius.radiusSm,
                  ),
                ),
                icon: _submitting
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: t.onAccent,
                        ),
                      )
                    : const Icon(LucideIcons.send, size: 16),
                label: Text(
                  _submitting ? 'در حال ارسال...' : 'ارسال چک‌این هفتگی',
                  style: GymTypography.control.copyWith(color: t.onAccent),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'سوابق چک‌این و بازخورد مربی',
                style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
              ),
              const SizedBox(height: 8),
              if (_loadingHistory)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_history.isEmpty)
                Text(
                  'هنوز چک‌اینی ثبت نکرده‌اید. اولین گزارش هفتگی را بفرستید تا مربی روند شما را دقیق‌تر تنظیم کند.',
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                )
              else
                for (final ci in _history)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: t.surfaceElevated,
                      borderRadius: GymRadius.radiusMd,
                      border: Border.all(
                        color: ci.status == 'reviewed'
                            ? t.accentBorder
                            : t.borderSubtle,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              ci.status == 'reviewed'
                                  ? 'بررسی‌شده توسط مربی'
                                  : 'در انتظار بررسی مربی',
                              style: GymTypography.metaStrong.copyWith(
                                color: ci.status == 'reviewed'
                                    ? t.success.fg
                                    : t.inkAccent,
                              ),
                            ),
                            const Spacer(),
                            if (ci.weightKg != null)
                              Text(
                                '${GymNumbers.digits(ci.weightKg!.toStringAsFixed(1))} کیلوگرم',
                                style: GymTypography.meta.copyWith(
                                  color: t.textSecondary,
                                ),
                              ),
                          ],
                        ),
                        if (ci.notes != null && ci.notes!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            ci.notes!,
                            style: GymTypography.meta.copyWith(
                              color: t.textPrimary,
                            ),
                          ),
                        ],
                        if (ci.trainerFeedback != null &&
                            ci.trainerFeedback!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: GymRadius.radiusSm,
                              border: Border.all(color: t.accentBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'بازخورد مربی:',
                                  style: GymTypography.metaStrong.copyWith(
                                    color: t.inkAccent,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  ci.trainerFeedback!,
                                  style: GymTypography.meta.copyWith(
                                    color: t.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
