import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/admin/models/admin_console_models.dart';
import 'package:gymaipro/admin/services/admin_console_service.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Platform-Wide Crash Reports & Triage Console
/// (Fixes P0 bug where admin previously only saw their own crashes).
class AdminCrashReportsScreen extends StatefulWidget {
  const AdminCrashReportsScreen({super.key});

  @override
  State<AdminCrashReportsScreen> createState() =>
      _AdminCrashReportsScreenState();
}

class _AdminCrashReportsScreenState extends State<AdminCrashReportsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<String> _triagingIds = <String>{};
  Timer? _debounce;
  int _requestSeq = 0;
  bool _loading = true;
  String? _error;
  String _status = 'open';
  bool _fatalOnly = false;
  AdminCrashesResponse? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final seq = ++_requestSeq;
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });
    try {
      final res = await AdminConsoleService.instance.listCrashes(
        status: _status,
        fatalOnly: _fatalOnly,
        search: _searchCtrl.text.trim(),
      );
      if (seq != _requestSeq) return;
      SafeSetState.call(this, () {
        _data = res;
        _loading = false;
      });
    } catch (e) {
      if (seq != _requestSeq) return;
      SafeSetState.call(this, () {
        _error = GymErrorCopy.from(e);
        _loading = false;
      });
    }
  }

  Future<void> _triage(AdminCrashReportItem item, String nextStatus) async {
    if (_triagingIds.contains(item.id)) return;
    SafeSetState.call(this, () => _triagingIds.add(item.id));
    try {
      await AdminConsoleService.instance.triageCrash(
        crashId: item.id,
        status: nextStatus,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(GymErrorCopy.from(e))),
      );
    } finally {
      SafeSetState.call(this, () => _triagingIds.remove(item.id));
    }
  }

  void _openStackSheet(AdminCrashReportItem item) {
    final p = TrainerConsolePalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.errorType,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'کپی Stack Trace',
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(
                        text: '${item.errorType}\n${item.errorMessage}\n\n${item.stackTrace}',
                      ),
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('متن خطا کپی شد')),
                    );
                  },
                  icon: Icon(LucideIcons.copy, size: 18, color: p.accent),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.errorMessage,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.5,
                color: p.textSecondary,
              ),
            ),
            if (item.stackTrace.isNotEmpty) ...[
              const SizedBox(height: 12),
              Directionality(
                textDirection: TextDirection.ltr,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: p.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: SelectableText(
                      item.stackTrace,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final counts = _data?.counts ?? const <String, int>{};
    final items = _data?.items ?? const <AdminCrashReportItem>[];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 300), _load);
            },
            decoration: InputDecoration(
              hintText: 'جستجو در پیام خطا، نسخه اپ یا نام کاربر...',
              prefixIcon: const Icon(LucideIcons.search, size: 18),
              filled: true,
              fillColor: p.surface,
              border: OutlineInputBorder(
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
                  selected: _status,
                  onSelected: (v) {
                    SafeSetState.call(this, () => _status = v);
                    _load();
                  },
                  options: [
                    TrainerFilterOption(
                      value: 'open',
                      label: 'باز',
                      count: counts['open'] ?? 0,
                      tone: TrainerTone.danger,
                    ),
                    TrainerFilterOption(
                      value: 'resolved',
                      label: 'حل‌شده',
                      count: counts['resolved'] ?? 0,
                      tone: TrainerTone.success,
                    ),
                    TrainerFilterOption(
                      value: 'ignored',
                      label: 'نادیده',
                      tone: TrainerTone.neutral,
                    ),
                    TrainerFilterOption(
                      value: 'all',
                      label: 'همه',
                      count: counts['all'] ?? 0,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                selected: _fatalOnly,
                label: const Text(
                  'فقط Fatal',
                  style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 11.5),
                ),
                onSelected: (v) {
                  SafeSetState.call(this, () => _fatalOnly = v);
                  _load();
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_error != null && _data != null) ...[
            TrainerErrorPanel(message: _error!, onRetry: _load),
            const SizedBox(height: 10),
          ],
          if (_loading && _data == null)
            const TrainerSkeletonBox(height: 130, radius: 14)
          else if (_error != null && _data == null)
            TrainerErrorPanel(message: _error!, onRetry: _load)
          else if (items.isEmpty)
            const TrainerEmptyPanel(
              icon: LucideIcons.checkCheck,
              title: 'گزارش کرشی در این فیلتر وجود ندارد',
              subtitle: 'کرش‌های تمام کاربران اپلیکیشن به صورت متمرکز اینجا گزارش می‌شوند.',
            )
          else
            for (final item in items) ...[
              TrainerPanel(
                onTap: () => _openStackSheet(item),
                borderColor: item.isFatal
                    ? p.tone(TrainerTone.danger).border
                    : p.border,
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.errorType,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (item.isFatal)
                          const TrainerStatusPill(
                            label: 'FATAL',
                            tone: TrainerTone.danger,
                            compact: true,
                          ),
                      ],
                    ),
                    if (item.errorMessage.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.errorMessage,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12,
                          color: p.textSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        TrainerStatusPill(
                          label: item.platform,
                          tone: TrainerTone.info,
                          compact: true,
                        ),
                        if (item.appVersion.isNotEmpty)
                          TrainerStatusPill(
                            label: 'v${item.appVersion}',
                            tone: TrainerTone.neutral,
                            compact: true,
                          ),
                        TrainerStatusPill(
                          label: item.user.displayName,
                          tone: TrainerTone.brand,
                          compact: true,
                        ),
                        TrainerStatusPill(
                          label: TrainerConsoleFormat.relativeTime(item.createdAt),
                          tone: TrainerTone.neutral,
                          compact: true,
                        ),
                      ],
                    ),
                    if (item.triageStatus == 'open') ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _triagingIds.contains(item.id)
                                  ? null
                                  : () => _triage(item, 'resolved'),
                              icon: const Icon(LucideIcons.check, size: 14),
                              label: const Text(
                                'برطرف شد',
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: _triagingIds.contains(item.id)
                                ? null
                                : () => _triage(item, 'ignored'),
                            child: const Text(
                              'نادیده بگیر',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}
