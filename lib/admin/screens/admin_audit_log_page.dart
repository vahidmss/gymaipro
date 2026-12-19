import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/admin/models/admin_console_models.dart';
import 'package:gymaipro/admin/services/admin_console_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Immutable Admin Audit Log & Diff Inspector modeled directly after Niventa's
/// `PlatformAuditPage` & `PlatformAuditInspector`.
class AdminAuditLogPage extends StatefulWidget {
  const AdminAuditLogPage({super.key});

  @override
  State<AdminAuditLogPage> createState() => _AdminAuditLogPageState();
}

class _AdminAuditLogPageState extends State<AdminAuditLogPage> {
  static const int _pageSize = 60;
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  int _requestSeq = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String _module = 'all';
  String _severity = 'all';
  int _total = 0;
  List<AdminAuditEntry> _items = <AdminAuditEntry>[];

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

  Future<void> _load({bool reset = true}) async {
    if (!reset && (_loadingMore || _items.length >= _total)) return;
    final seq = ++_requestSeq;
    final offset = reset ? 0 : _items.length;
    SafeSetState.call(this, () {
      if (reset) {
        _loading = true;
        _error = null;
      } else {
        _loadingMore = true;
      }
    });
    try {
      final res = await AdminConsoleService.instance.listAuditLogs(
        module: _module,
        severity: _severity,
        search: _searchCtrl.text.trim(),
        limit: _pageSize,
        offset: offset,
      );
      if (seq != _requestSeq) return;
      SafeSetState.call(this, () {
        _total = res.total;
        _items = reset
            ? res.items
            : <AdminAuditEntry>[..._items, ...res.items];
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (seq != _requestSeq) return;
      SafeSetState.call(this, () {
        if (reset) {
          _error = 'خطا در بارگذاری گزارش ممیزی';
        }
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _load);
  }

  void _openInspector(AdminAuditEntry entry) {
    final p = TrainerConsolePalette.of(context);
    const encoder = JsonEncoder.withIndent('  ');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.68,
        maxChildSize: 0.92,
        builder: (_, scrollCtrl) => Directionality(
          textDirection: TextDirection.rtl,
          child: ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              Row(
                children: [
                  Icon(LucideIcons.scrollText, size: 19, color: p.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'جزئیات رویداد ممیزی',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  TrainerStatusPill(
                    label: _severityLabel(entry.severity),
                    tone: _severityTone(entry.severity),
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                entry.summary,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              TrainerPanel(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    _kvRow(p, 'اکشن سیستمی', entry.action, copyable: true),
                    _kvRow(p, 'ماژول', _moduleLabel(entry.module)),
                    _kvRow(p, 'عامل (ادمین)', entry.actorName),
                    if (entry.targetId != null)
                      _kvRow(
                        p,
                        'شناسه هدف',
                        '${entry.targetType ?? ''} · ${entry.targetId}',
                        copyable: true,
                      ),
                    _kvRow(
                      p,
                      'زمان ثبت',
                      '${TrainerConsoleFormat.jalaliDate(entry.createdAt)} · ${TrainerConsoleFormat.relativeTime(entry.createdAt)}',
                    ),
                    if (entry.reason != null && entry.reason!.isNotEmpty)
                      _kvRow(p, 'دلیل ثبت‌شده', entry.reason!),
                  ],
                ),
              ),
              if (entry.beforeState != null) ...[
                const SizedBox(height: 14),
                Text(
                  'وضعیت قبل از تغییر (Before)',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: p.tone(TrainerTone.danger).fg,
                  ),
                ),
                const SizedBox(height: 6),
                _JsonDiffBox(
                  jsonText: encoder.convert(entry.beforeState),
                  borderColor: p.tone(TrainerTone.danger).border,
                ),
              ],
              if (entry.afterState != null) ...[
                const SizedBox(height: 14),
                Text(
                  'وضعیت پس از تغییر (After)',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: p.tone(TrainerTone.success).fg,
                  ),
                ),
                const SizedBox(height: 6),
                _JsonDiffBox(
                  jsonText: encoder.convert(entry.afterState),
                  borderColor: p.tone(TrainerTone.success).border,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _kvRow(
    TrainerConsolePalette p,
    String k,
    String v, {
    bool copyable = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              k,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 11.5,
                color: p.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
          ),
          if (copyable)
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: v));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('کپی شد')),
                );
              },
              child: Icon(LucideIcons.copy, size: 14, color: p.textTertiary),
            ),
        ],
      ),
    );
  }

  static TrainerTone _severityTone(String sev) {
    return switch (sev) {
      'critical' => TrainerTone.danger,
      'warning' => TrainerTone.warning,
      _ => TrainerTone.info,
    };
  }

  static String _severityLabel(String sev) {
    return switch (sev) {
      'critical' => 'بحرانی',
      'warning' => 'هشدار',
      _ => 'عادی',
    };
  }

  static String _moduleLabel(String m) {
    return switch (m) {
      'users' => 'کاربران',
      'moderation' => 'ممیزی محتوا',
      'finance' => 'مالی',
      'pricing' => 'قیمت‌گذاری',
      'comms' => 'ارتباطات',
      'system' => 'سیستم',
      _ => m,
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 1100 ? 24.0 : 14.0;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
        children: [
          TrainerModuleHero(
            title: 'گزارش ممیزی تغییرناپذیر (Audit Log)',
            subtitle:
                'تاریخچه کامل اقدامات مدیریتی و مالی با امکان بازبینی وضعیت قبل و بعد هر تغییر',
            icon: LucideIcons.scrollText,
            badgeLabel: '${TrainerConsoleFormat.count(_total)} رویداد',
            badgeTone: TrainerTone.brand,
            onRefresh: _load,
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _searchCtrl,
            onChanged: _onSearch,
            decoration: InputDecoration(
              hintText: 'جستجو در شرح، اکشن، دلیل، ادمین یا شناسه هدف...',
              prefixIcon: const Icon(LucideIcons.search, size: 18),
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

          TrainerFilterStrip(
            selected: _module,
            onSelected: (v) {
              SafeSetState.call(this, () => _module = v);
              _load();
            },
            options: const [
              TrainerFilterOption(value: 'all', label: 'همه ماژول‌ها'),
              TrainerFilterOption(value: 'users', label: 'کاربران', tone: TrainerTone.brand),
              TrainerFilterOption(value: 'moderation', label: 'ممیزی محتوا', tone: TrainerTone.warning),
              TrainerFilterOption(value: 'finance', label: 'مالی', tone: TrainerTone.success),
              TrainerFilterOption(value: 'pricing', label: 'قیمت‌گذاری', tone: TrainerTone.info),
              TrainerFilterOption(value: 'comms', label: 'ارتباطات', tone: TrainerTone.violet),
              TrainerFilterOption(value: 'system', label: 'سیستم', tone: TrainerTone.danger),
            ],
          ),
          const SizedBox(height: 8),

          TrainerFilterStrip(
            selected: _severity,
            onSelected: (v) {
              SafeSetState.call(this, () => _severity = v);
              _load();
            },
            options: const [
              TrainerFilterOption(value: 'all', label: 'همه شدت‌ها'),
              TrainerFilterOption(value: 'critical', label: 'بحرانی', tone: TrainerTone.danger),
              TrainerFilterOption(value: 'warning', label: 'هشدار', tone: TrainerTone.warning),
              TrainerFilterOption(value: 'info', label: 'عادی', tone: TrainerTone.info),
            ],
          ),
          const SizedBox(height: 14),

          if (_loading && _items.isEmpty)
            const Column(
              children: [
                TrainerSkeletonBox(height: 86, radius: 14),
                SizedBox(height: 8),
                TrainerSkeletonBox(height: 86, radius: 14),
              ],
            )
          else if (_error != null && _items.isEmpty)
            TrainerErrorPanel(message: _error!, onRetry: _load)
          else if (_items.isEmpty)
            const TrainerEmptyPanel(
              icon: LucideIcons.scrollText,
              title: 'رویدادی با این فیلتر یافت نشد',
              subtitle: 'فیلترها را تغییر دهید یا منتظر ثبت رویدادهای بعدی باشید.',
            )
          else
            TrainerPanel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _items.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.borderSubtle),
                    InkWell(
                      onTap: () => _openInspector(_items[i]),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            TrainerStatusPill(
                              label: _moduleLabel(_items[i].module),
                              tone: _severityTone(_items[i].severity),
                              compact: true,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _items[i].summary,
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${_items[i].actorName} · ${_items[i].action} · ${TrainerConsoleFormat.relativeTime(_items[i].createdAt)}',
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 11,
                                      color: p.textSecondary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              LucideIcons.chevronLeft,
                              size: 16,
                              color: p.textTertiary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (!_loading && _items.length < _total) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loadingMore ? null : () => _load(reset: false),
              icon: _loadingMore
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.chevronDown, size: 16),
              label: Text(
                _loadingMore
                    ? 'در حال بارگذاری...'
                    : 'نمایش بیشتر (${TrainerConsoleFormat.count(_items.length)} از ${TrainerConsoleFormat.count(_total)})',
                style: const TextStyle(fontFamily: AppTheme.fontFamily),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _JsonDiffBox extends StatelessWidget {
  const _JsonDiffBox({required this.jsonText, required this.borderColor});

  final String jsonText;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: borderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: SelectableText(
            jsonText,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              color: p.textPrimary,
              height: 1.45,
            ),
          ),
        ),
      ),
    );
  }
}
