import 'package:flutter/material.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TrainerCheckInReviewResult {
  const TrainerCheckInReviewResult({this.feedback});

  /// Null when trainer submitted an empty feedback box.
  final String? feedback;
}

/// Crash-free weekly check-in review modal owning its [TextEditingController]
/// inside [State.dispose] (safe across Android IME hide & route exit animations).
class TrainerCheckInReviewSheet extends StatefulWidget {
  const TrainerCheckInReviewSheet({required this.checkIn, super.key});

  final TrainerCheckInModel checkIn;

  static Future<TrainerCheckInReviewResult?> show(
    BuildContext context, {
    required TrainerCheckInModel checkIn,
  }) {
    final p = TrainerConsolePalette.of(context);
    return showModalBottomSheet<TrainerCheckInReviewResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => TrainerCheckInReviewSheet(checkIn: checkIn),
    );
  }

  @override
  State<TrainerCheckInReviewSheet> createState() =>
      _TrainerCheckInReviewSheetState();
}

class _TrainerCheckInReviewSheetState extends State<TrainerCheckInReviewSheet> {
  static const List<String> _presets = <String>[
    'عالی بود، همین روند رو ادامه بده 💪',
    'کالری روزانه رو کمی اصلاح می‌کنیم',
    'هفته بعد وزنه‌ها رو ۵٪ افزایش بده',
    'خواب و ریکاوری این هفته اولویت داره',
  ];

  late final TextEditingController _feedbackCtrl;
  bool _submitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _feedbackCtrl = TextEditingController(
      text: widget.checkIn.trainerFeedback ?? '',
    );
  }

  @override
  void dispose() {
    _feedbackCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(String preset) {
    final current = _feedbackCtrl.text.trim();
    final next = current.isEmpty ? preset : '$current\n$preset';
    _feedbackCtrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  void _openPhotoPreview(String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            InteractiveViewer(
              child: GymaiNetworkImage(
                imageUrl: url,
                fit: BoxFit.contain,
                errorWidget: const Padding(
                  padding: EdgeInsets.all(32),
                  child: Icon(
                    LucideIcons.imageOff,
                    color: Colors.white70,
                    size: 40,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: IconButton(
                onPressed: () => Navigator.pop(ctx),
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                icon: const Icon(LucideIcons.x, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final trimmed = _feedbackCtrl.text.trim();
    final feedback = trimmed.isEmpty ? null : trimmed;
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      await TrainerConsoleService.instance.reviewCheckIn(
        checkInId: widget.checkIn.id,
        feedback: feedback,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        TrainerCheckInReviewResult(feedback: feedback),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = GymErrorCopy.from(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final item = widget.checkIn;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final athleteName = item.athlete?.displayName ?? 'شاگرد';

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.border,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const SizedBox(width: 40, height: 4),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'بررسی چک‌این $athleteName',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      if (item.createdAt != null)
                        Text(
                          '${TrainerConsoleFormat.jalaliDate(item.createdAt)} · ${TrainerConsoleFormat.relativeTime(item.createdAt)}',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11.5,
                            color: p.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'بستن',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(LucideIcons.x, size: 18, color: p.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (item.weightKg != null)
                  TrainerStatusPill(
                    label:
                        'وزن: ${TrainerConsoleFormat.toPersianDigits(item.weightKg!.toStringAsFixed(1))} ک‌گ',
                    tone: TrainerTone.brand,
                    compact: true,
                  ),
                if (item.adherenceScore != null)
                  TrainerStatusPill(
                    label:
                        'پایبندی: ${TrainerConsoleFormat.count(item.adherenceScore!)}٪',
                    tone: item.adherenceScore! >= 75
                        ? TrainerTone.success
                        : TrainerTone.warning,
                    compact: true,
                  ),
                if (item.sleepQuality != null)
                  TrainerStatusPill(
                    label:
                        'خواب: ${TrainerConsoleFormat.count(item.sleepQuality!)}/۵',
                    tone: TrainerTone.info,
                    compact: true,
                  ),
                if (item.energyLevel != null)
                  TrainerStatusPill(
                    label:
                        'انرژی: ${TrainerConsoleFormat.count(item.energyLevel!)}/۵',
                    tone: TrainerTone.success,
                    compact: true,
                  ),
                if (item.sorenessLevel != null)
                  TrainerStatusPill(
                    label:
                        'کوفتگی: ${TrainerConsoleFormat.count(item.sorenessLevel!)}/۵',
                    tone: item.sorenessLevel! >= 4
                        ? TrainerTone.danger
                        : TrainerTone.neutral,
                    compact: true,
                  ),
              ],
            ),
            if (item.notes != null && item.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.borderSubtle),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    item.notes!,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12.5,
                      color: p.textPrimary,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
            ],
            if (item.photos.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'تصاویر پیشرفت (${TrainerConsoleFormat.count(item.photos.length)})',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 78,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: item.photos.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final url = item.photos[idx];
                    return InkWell(
                      onTap: () => _openPhotoPreview(url),
                      borderRadius: BorderRadius.circular(12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 78,
                          height: 78,
                          color: p.surfaceElevated,
                          child: GymaiNetworkImage(
                            imageUrl: url,
                            width: 78,
                            height: 78,
                            fit: BoxFit.cover,
                            errorWidget: Center(
                              child: Icon(
                                LucideIcons.imageOff,
                                size: 20,
                                color: p.textTertiary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'پاسخ‌های آماده سریع',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final preset in _presets)
                  ActionChip(
                    onPressed: () => _applyPreset(preset),
                    backgroundColor: p.surfaceElevated,
                    side: BorderSide(color: p.border),
                    label: Text(
                      preset,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _feedbackCtrl,
              maxLines: 4,
              minLines: 3,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 13,
                color: p.textPrimary,
              ),
              decoration: InputDecoration(
                labelText: 'بازخورد مربی',
                hintText:
                    'مثلاً: پیشرفت وزنت عالیه! هفته بعد وزنه حرکات اصلی رو ۵ درصد افزایش بده...',
                hintStyle: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12.5,
                  color: p.textTertiary,
                ),
                filled: true,
                fillColor: p.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: p.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: p.border),
                ),
              ),
            ),
            if (_submitError != null) ...[
              const SizedBox(height: 10),
              Text(
                _submitError!,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12,
                  color: p.tone(TrainerTone.danger).fg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _submitting
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: p.onAccent,
                      ),
                    )
                  : const Icon(LucideIcons.checkCheck, size: 17),
              label: Text(
                _submitting ? 'در حال ثبت...' : 'ثبت بازخورد و تکمیل بررسی',
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
