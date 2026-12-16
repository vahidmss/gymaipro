import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Structured Weekly Check-In Triage Queue (Everfit / TrueCoach inspired).
class TrainerCheckInsPage extends StatefulWidget {
  const TrainerCheckInsPage({
    super.key,
    this.onOpenClient360,
    this.onDataChanged,
  });

  final void Function(String athleteId, String athleteName)? onOpenClient360;
  final VoidCallback? onDataChanged;

  @override
  State<TrainerCheckInsPage> createState() => _TrainerCheckInsPageState();
}

class _TrainerCheckInsPageState extends State<TrainerCheckInsPage> {
  bool _loading = true;
  String? _error;
  String _statusFilter = 'pending';
  List<TrainerCheckInModel> _items = <TrainerCheckInModel>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });
    try {
      final list = await TrainerConsoleService.instance.getCheckIns(
        status: _statusFilter == 'all' ? null : _statusFilter,
      );
      SafeSetState.call(this, () {
        _items = list;
        _loading = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _error = 'خطا در بارگذاری چک‌این‌ها';
        _loading = false;
      });
    }
  }

  Future<void> _openReviewDialog(TrainerCheckInModel item) async {
    final p = TrainerConsolePalette.of(context);
    final controller = TextEditingController(text: item.trainerFeedback ?? '');
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ثبت بازخورد چک‌این ${item.athlete?.displayName ?? 'شاگرد'}',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              maxLines: 4,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 13,
                color: p.textPrimary,
              ),
              decoration: InputDecoration(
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
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(LucideIcons.checkCheck, size: 17),
              label: const Text(
                'ثبت بازخورد و تکمیل بررسی',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) {
      controller.dispose();
      return;
    }

    final feedback = controller.text.trim();
    controller.dispose();

    try {
      await TrainerConsoleService.instance.reviewCheckIn(
        checkInId: item.id,
        feedback: feedback.isEmpty ? null : feedback,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'چک‌این با موفقیت بررسی شد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      await _load();
      widget.onDataChanged?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'خطا در ثبت بازخورد: $e',
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 1100 ? 24.0 : 14.0;
    final pendingCount = _items.where((i) => i.status == 'pending').length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
        children: [
          TrainerModuleHero(
            title: 'صف چک‌این هفتگی شاگردان',
            subtitle:
                'بررسی سریع وزن، کیفیت خواب، انرژی، کوفتگی عضلانی و ثبت بازخورد مربی',
            icon: LucideIcons.clipboardCheck,
            badgeLabel: pendingCount > 0
                ? '${TrainerConsoleFormat.count(pendingCount)} بررسی‌نشده'
                : 'مرتب',
            badgeTone: pendingCount > 0 ? TrainerTone.violet : TrainerTone.success,
            onRefresh: _load,
          ),
          const SizedBox(height: 14),
          TrainerFilterStrip(
            selected: _statusFilter,
            onSelected: (v) {
              if (_statusFilter == v) return;
              SafeSetState.call(this, () => _statusFilter = v);
              _load();
            },
            options: const [
              TrainerFilterOption(
                value: 'pending',
                label: 'در انتظار بررسی',
                tone: TrainerTone.violet,
              ),
              TrainerFilterOption(
                value: 'reviewed',
                label: 'بررسی‌شده',
                tone: TrainerTone.success,
              ),
              TrainerFilterOption(
                value: 'all',
                label: 'همه چک‌این‌ها',
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading && _items.isEmpty)
            const Column(
              children: [
                TrainerSkeletonBox(height: 138, radius: 16),
                SizedBox(height: 10),
                TrainerSkeletonBox(height: 138, radius: 16),
              ],
            )
          else if (_error != null && _items.isEmpty)
            TrainerErrorPanel(message: _error!, onRetry: _load)
          else if (_items.isEmpty)
            const TrainerEmptyPanel(
              icon: LucideIcons.clipboardCheck,
              title: 'چک‌اینی در این فهرست وجود ندارد',
              subtitle:
                  'از داخل پرونده ۳۶۰ درجه هر شاگرد نیز می‌توانید چک‌این جدید ثبت کنید.',
            )
          else
            for (final item in _items) ...[
              _CheckInCard(
                item: item,
                onReview: () => _openReviewDialog(item),
                onOpenClient: item.athlete == null || widget.onOpenClient360 == null
                    ? null
                    : () => widget.onOpenClient360!(
                          item.athlete!.id,
                          item.athlete!.displayName,
                        ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _CheckInCard extends StatelessWidget {
  const _CheckInCard({
    required this.item,
    required this.onReview,
    this.onOpenClient,
  });

  final TrainerCheckInModel item;
  final VoidCallback onReview;
  final VoidCallback? onOpenClient;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final isPending = item.status == 'pending';
    final name = item.athlete?.displayName ?? 'شاگرد';

    return TrainerPanel(
      borderColor: isPending ? p.tone(TrainerTone.violet).border : p.border,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                onTap: onOpenClient,
                borderRadius: BorderRadius.circular(99),
                child: TrainerAvatar(
                  name: name,
                  imageUrl: item.athlete?.avatarUrl,
                  size: 40,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      '${TrainerConsoleFormat.jalaliDate(item.createdAt)} · ${TrainerConsoleFormat.relativeTime(item.createdAt)}',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              TrainerStatusPill(
                label: isPending ? 'در انتظار بررسی' : 'بررسی‌شده',
                tone: isPending ? TrainerTone.violet : TrainerTone.success,
                compact: true,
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
                  label: 'خواب: ${TrainerConsoleFormat.count(item.sleepQuality!)}/۵',
                  tone: TrainerTone.info,
                  compact: true,
                ),
              if (item.energyLevel != null)
                TrainerStatusPill(
                  label: 'انرژی: ${TrainerConsoleFormat.count(item.energyLevel!)}/۵',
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
          if (item.notes != null && item.notes!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              item.notes!,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.5,
                color: p.textPrimary,
                height: 1.5,
              ),
            ),
          ],
          if (item.trainerFeedback != null &&
              item.trainerFeedback!.isNotEmpty) ...[
            const SizedBox(height: 10),
            DecoratedBox(
              decoration: BoxDecoration(
                color: p.accentSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.accentBorder),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  'بازخورد مربی: ${item.trainerFeedback!}',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    color: p.textPrimary,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onReview,
                  style: FilledButton.styleFrom(
                    backgroundColor: isPending ? p.accent : p.surfaceElevated,
                    foregroundColor: isPending ? p.onAccent : p.textPrimary,
                    elevation: 0,
                    side: isPending ? null : BorderSide(color: p.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: Icon(
                    isPending ? LucideIcons.checkCheck : LucideIcons.pencil,
                    size: 15,
                  ),
                  label: Text(
                    isPending ? 'ثبت بازخورد و تأیید' : 'ویرایش بازخورد',
                    style: const TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              if (onOpenClient != null) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onOpenClient,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.textPrimary,
                    side: BorderSide(color: p.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'پرونده ۳۶۰',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
