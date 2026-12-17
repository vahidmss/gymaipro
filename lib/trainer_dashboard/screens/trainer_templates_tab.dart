import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/trainer_dashboard/widgets/trainer_template_editor_sheet.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// استودیوی قالب‌های واقعی تمرینی و غذایی با ویرایش، جستجو و تخصیص یک‌کلیکی.
class TrainerTemplatesTab extends StatefulWidget {
  const TrainerTemplatesTab({super.key});

  @override
  State<TrainerTemplatesTab> createState() => _TrainerTemplatesTabState();
}

class _TrainerTemplatesTabState extends State<TrainerTemplatesTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  String _kindFilter = 'all';
  String _query = '';
  List<TrainerProgramTemplateModel> _templates = <TrainerProgramTemplateModel>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });
    try {
      final list = await TrainerConsoleService.instance.getTemplates(
        kind: _kindFilter == 'all' ? null : _kindFilter,
      );
      SafeSetState.call(this, () {
        _templates = list;
        _loading = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _error = 'خطا در بارگذاری قالب‌های برنامه';
        _loading = false;
      });
    }
  }

  Future<void> _openEditor([TrainerProgramTemplateModel? existing]) async {
    final saved = await TrainerTemplateEditorSheet.show(
      context,
      initialTemplate: existing,
    );
    if (saved == true && mounted) {
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'قالب جدید با موفقیت ذخیره شد'
                : 'تغییرات قالب ذخیره شد',
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: AppTheme.successColor,
        ),
      );
    }
  }

  Future<void> _assignToStudent(TrainerProgramTemplateModel template) async {
    final assigned = await TrainerAssignTemplateSheet.showForTemplate(
      context,
      template: template,
    );
    if (assigned == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'قالب با موفقیت به شاگرد تخصیص یافت',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: AppTheme.successColor,
        ),
      );
      await _load();
    }
  }

  Future<void> _deleteTemplate(TrainerProgramTemplateModel t) async {
    final p = TrainerConsolePalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: p.surface,
          title: Text(
            'حذف قالب',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          content: Text(
            'آیا از حذف قالب «${t.title}» مطمئن هستید؟ برنامه‌هایی که قبلاً به شاگردان داده شده‌اند حذف نمی‌شوند.',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              color: p.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: p.tone(TrainerTone.danger).fg,
                foregroundColor: Colors.white,
              ),
              child: const Text('حذف قالب'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await TrainerConsoleService.instance.deleteTemplate(t.id);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'قالب حذف شد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('خطا در حذف قالب: $e'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  String _structureSummary(TrainerProgramTemplateModel t) {
    if (t.kind == 'workout') {
      final rawSessions = t.payload['sessions'];
      if (rawSessions is List && rawSessions.isNotEmpty) {
        var totalEx = 0;
        for (final s in rawSessions) {
          if (s is Map && s['exercises'] is List) {
            totalEx += (s['exercises'] as List).length;
          }
        }
        return '${TrainerConsoleFormat.count(rawSessions.length)} جلسه · ${TrainerConsoleFormat.count(totalEx)} حرکت';
      }
      return 'ساختار متنی';
    }
    final cal = (t.payload['target_calories'] as num?)?.toInt() ?? 0;
    final pro = (t.payload['target_protein'] as num?)?.toInt() ?? 0;
    if (cal > 0) {
      return '${TrainerConsoleFormat.count(cal)} کالری · ${TrainerConsoleFormat.count(pro)}g پروتئین';
    }
    return 'قالب تغذیه';
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final q = _query.trim().toLowerCase();
    final visible = q.isEmpty
        ? _templates
        : _templates.where((t) {
            return t.title.toLowerCase().contains(q) ||
                (t.description?.toLowerCase().contains(q) ?? false) ||
                (t.goalTag?.toLowerCase().contains(q) ?? false);
          }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'جستجوی قالب بر اساس عنوان یا هدف...',
              prefixIcon: const Icon(LucideIcons.search, size: 17),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(LucideIcons.x, size: 16),
                    )
                  : null,
              isDense: true,
              filled: true,
              fillColor: p.surface,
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TrainerFilterStrip(
                  selected: _kindFilter,
                  onSelected: (v) {
                    SafeSetState.call(this, () => _kindFilter = v);
                    _load();
                  },
                  options: const [
                    TrainerFilterOption(value: 'all', label: 'همه قالب‌ها'),
                    TrainerFilterOption(
                      value: 'workout',
                      label: 'تمرینی',
                      tone: TrainerTone.brand,
                    ),
                    TrainerFilterOption(
                      value: 'meal',
                      label: 'غذایی',
                      tone: TrainerTone.success,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _openEditor,
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: const Text(
                  'قالب جدید',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading && _templates.isEmpty)
            const Column(
              children: [
                TrainerSkeletonBox(height: 118, radius: 16),
                SizedBox(height: 10),
                TrainerSkeletonBox(height: 118, radius: 16),
              ],
            )
          else if (_error != null && _templates.isEmpty)
            TrainerErrorPanel(message: _error!, onRetry: _load)
          else if (visible.isEmpty)
            TrainerEmptyPanel(
              icon: LucideIcons.copyCheck,
              title: _templates.isEmpty
                  ? 'هنوز قالب برنامه‌ای نساخته‌اید'
                  : 'قالبی با این فیلتر پیدا نشد',
              subtitle:
                  'قالب‌های تمرینی (با جلسات و حرکات واقعی) و غذایی (با کالری و ماکرو) را بسازید و با یک کلیک به شاگردان بدهید.',
              actionLabel: 'ایجاد قالب جدید',
              onAction: _openEditor,
            )
          else
            for (final t in visible) ...[
              TrainerPanel(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: p
                                .tone(
                                  t.kind == 'workout'
                                      ? TrainerTone.brand
                                      : TrainerTone.success,
                                )
                                .bg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(
                              t.kind == 'workout'
                                  ? LucideIcons.dumbbell
                                  : LucideIcons.utensils,
                              size: 17,
                              color: p
                                  .tone(
                                    t.kind == 'workout'
                                        ? TrainerTone.brand
                                        : TrainerTone.success,
                                  )
                                  .fg,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.title,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _structureSummary(t),
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 11.5,
                                  color: p.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (t.description != null &&
                                  t.description!.isNotEmpty)
                                Text(
                                  t.description!,
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 11.5,
                                    color: p.textSecondary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'ویرایش قالب',
                          onPressed: () => _openEditor(t),
                          icon: Icon(
                            LucideIcons.pencil,
                            size: 16,
                            color: p.textSecondary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'حذف قالب',
                          onPressed: () => _deleteTemplate(t),
                          icon: Icon(
                            LucideIcons.trash2,
                            size: 16,
                            color: p.tone(TrainerTone.danger).fg,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        TrainerStatusPill(
                          label:
                              '${TrainerConsoleFormat.count(t.durationWeeks)} هفته',
                          tone: TrainerTone.info,
                          compact: true,
                        ),
                        if (t.goalTag != null && t.goalTag!.isNotEmpty)
                          TrainerStatusPill(
                            label: t.goalTag!,
                            tone: TrainerTone.brand,
                            compact: true,
                          ),
                        if (t.levelTag != null && t.levelTag!.isNotEmpty)
                          TrainerStatusPill(
                            label: t.levelTag!,
                            tone: TrainerTone.neutral,
                            compact: true,
                          ),
                        TrainerStatusPill(
                          label:
                              '${TrainerConsoleFormat.count(t.usageCount)} بار تخصیص',
                          tone: TrainerTone.violet,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () => _assignToStudent(t),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.accentSoft,
                        foregroundColor: p.accent,
                        elevation: 0,
                        side: BorderSide(color: p.accentBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(LucideIcons.userPlus, size: 15),
                      label: const Text(
                        'تخصیص یک‌کلیکی به شاگرد',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}
