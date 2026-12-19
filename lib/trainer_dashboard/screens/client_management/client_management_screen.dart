import 'dart:async';
import 'package:flutter/material.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_management_shell.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/screens/client_management/client_360_detail_screen.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_client_service.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/trainer_dashboard/services/user_search_service.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Enriched Client Roster CRM modeled after Niventa's `ManagementMembersPage`.
class ClientManagementScreen extends StatefulWidget {
  const ClientManagementScreen({
    super.key,
    this.initialSegment,
    this.segmentNonce = 0,
    this.onDataChanged,
  });

  final String? initialSegment;
  final int segmentNonce;
  final VoidCallback? onDataChanged;

  @override
  State<ClientManagementScreen> createState() => _ClientManagementScreenState();
}

class _ClientManagementScreenState extends State<ClientManagementScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  bool _loading = true;
  String? _error;
  late String _segment;
  TrainerClientRosterResponse? _roster;

  @override
  void initState() {
    super.initState();
    _segment = widget.initialSegment ?? 'all';
    _load();
  }

  @override
  void didUpdateWidget(covariant ClientManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSegment != null &&
        (widget.initialSegment != oldWidget.initialSegment ||
            widget.segmentNonce != oldWidget.segmentNonce)) {
      if (_segment != widget.initialSegment) {
        SafeSetState.call(this, () => _segment = widget.initialSegment!);
        _load();
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  int _loadSeq = 0;

  Future<void> _load() async {
    final seq = ++_loadSeq;
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });
    try {
      final res = await TrainerConsoleService.instance.getClients(
        search: _searchCtrl.text.trim(),
        segment: _segment,
      );
      if (seq != _loadSeq) return;
      SafeSetState.call(this, () {
        _roster = res;
        _loading = false;
      });
    } catch (e) {
      if (seq != _loadSeq) return;
      SafeSetState.call(this, () {
        _error = 'خطا در بارگذاری فهرست شاگردان';
        _loading = false;
      });
    }
  }

  void _onSearchChanged(String _) {
    SafeSetState.call(this, () {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _load);
  }

  void _openClient360(TrainerClientRosterItem item) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => Client360DetailScreen(
              athleteId: item.athlete.id,
              athleteName: item.athlete.displayName,
            ),
          ),
        )
        .then((_) {
          _load();
          widget.onDataChanged?.call();
        });
  }

  void _openChat(TrainerAthleteBrief athlete) {
    Navigator.of(context).pushNamed(
      '/chat',
      arguments: <String, dynamic>{
        'otherUserId': athlete.id,
        'otherUserName': athlete.displayName,
      },
    );
  }

  void _openBuilder(TrainerClientRosterItem item, {required bool isDiet}) {
    Navigator.of(context)
        .pushNamed(
          isDiet ? '/meal-plan-builder' : '/workout-program-builder',
          arguments: <String, dynamic>{
            'targetUserId': item.athlete.id,
            'targetUserName': item.athlete.displayName,
            if (item.activeSubscription != null)
              'subscriptionId': item.activeSubscription!.id,
          },
        )
        .then((_) {
          _load();
          widget.onDataChanged?.call();
        });
  }

  Future<void> _confirmAndUpdateStatus(
    TrainerClientRosterItem item, {
    required String nextStatus,
    required String title,
    required String message,
    required String confirmLabel,
    required String successMessage,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 13,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _updateRelationStatus(item, nextStatus, successMessage);
  }

  Future<void> _updateRelationStatus(
    TrainerClientRosterItem item,
    String nextStatus,
    String successMessage,
  ) async {
    final trainerId = GymBackend.instance.client.auth.currentUser?.id;
    if (trainerId == null) return;
    try {
      await TrainerClientService().updateRelationshipStatus(
        trainerId: trainerId,
        clientId: item.athlete.id,
        status: nextStatus,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            successMessage,
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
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
            'خطا در تغییر وضعیت: $e',
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
    }
  }

  Future<void> _respondPending(
    TrainerClientRosterItem item, {
    required bool accept,
  }) async {
    try {
      await TrainerConsoleService.instance.respondToClientRequest(
        item.athlete.id,
        accept: accept,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept ? 'درخواست شاگردی تأیید شد' : 'درخواست شاگردی رد شد',
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      await _load();
      widget.onDataChanged?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا: $e')),
      );
    }
  }

  Future<void> _openAddClientSheet() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TrainerConsolePalette.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _AddStudentSheet(),
    );
    if (added == true) {
      await _load();
      widget.onDataChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final inShell = TrainerChromeScope.isInsideShell(context);
    final counts = _roster?.counts ?? const <String, int>{};
    final items = _roster?.items ?? const <TrainerClientRosterItem>[];
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 1100 ? 24.0 : 14.0;

    final content = RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
        children: [
          TrainerModuleHero(
            title: 'مدیریت شاگردان',
            subtitle:
                'پایش پایبندی هفتگی، وضعیت اشتراک و دسترسی یک‌کلیکی به پرونده ۳۶۰ درجه هر شاگرد',
            icon: LucideIcons.users,
            badgeLabel:
                '${TrainerConsoleFormat.count(counts['active'] ?? 0)} فعال',
            badgeTone: TrainerTone.brand,
            onRefresh: _load,
            primaryAction: TrainerHeroAction(
              label: 'افزودن شاگرد',
              icon: LucideIcons.userPlus,
              onPressed: _openAddClientSheet,
            ),
          ),
          const SizedBox(height: 14),

          // Search Bar (Niventa _SearchBar pattern)
          TextField(
            controller: _searchCtrl,
            onChanged: _onSearchChanged,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              color: p.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: 'جستجو با نام، نام کاربری، هدف یا یادداشت سنجاق‌شده...',
              hintStyle: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.5,
                color: p.textTertiary,
              ),
              prefixIcon: Icon(
                LucideIcons.search,
                size: 18,
                color: p.textSecondary,
              ),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(LucideIcons.x, size: 16, color: p.textTertiary),
                      onPressed: () {
                        _searchCtrl.clear();
                        _load();
                      },
                    )
                  : null,
              filled: true,
              fillColor: p.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 11,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: BorderSide(color: p.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: BorderSide(color: p.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: BorderSide(color: p.accent, width: 1.3),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Smart Segmentation Chips
          TrainerFilterStrip(
            selected: _segment,
            onSelected: (v) {
              if (_segment == v) return;
              SafeSetState.call(this, () => _segment = v);
              _load();
            },
            options: [
              TrainerFilterOption(
                value: 'all',
                label: 'همه',
                count: counts['all'] ?? 0,
              ),
              TrainerFilterOption(
                value: 'active',
                label: 'فعال',
                count: counts['active'] ?? 0,
                tone: TrainerTone.success,
              ),
              TrainerFilterOption(
                value: 'attention',
                label: 'نیازمند توجه',
                count: counts['attention'] ?? 0,
                tone: TrainerTone.warning,
              ),
              TrainerFilterOption(
                value: 'expiring',
                label: 'در حال انقضا',
                count: counts['expiring'] ?? 0,
                tone: TrainerTone.danger,
              ),
              TrainerFilterOption(
                value: 'pending',
                label: 'در انتظار تأیید',
                count: counts['pending'] ?? 0,
                tone: TrainerTone.info,
              ),
              TrainerFilterOption(
                value: 'ended',
                label: 'پایان‌یافته',
                count: counts['ended'] ?? 0,
                tone: TrainerTone.neutral,
              ),
              TrainerFilterOption(
                value: 'blocked',
                label: 'مسدودشده',
                count: counts['blocked'] ?? 0,
                tone: TrainerTone.danger,
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_loading && _roster == null)
            const Column(
              children: [
                TrainerSkeletonBox(height: 140, radius: 16),
                SizedBox(height: 10),
                TrainerSkeletonBox(height: 140, radius: 16),
              ],
            )
          else if (_error != null && _roster == null)
            TrainerErrorPanel(message: _error!, onRetry: _load)
          else if (items.isEmpty)
            TrainerEmptyPanel(
              icon: LucideIcons.users,
              title: 'شاگردی در این فیلتر یافت نشد',
              subtitle:
                  'با دکمه «افزودن شاگرد» می‌توانید ورزشکاران جدید را مستقیماً به لیست خود اضافه کنید.',
              actionLabel: 'افزودن شاگرد جدید',
              onAction: _openAddClientSheet,
            )
          else
            for (final item in items) ...[
              _ClientRosterCard(
                item: item,
                onOpen360: () => _openClient360(item),
                onChat: () => _openChat(item.athlete),
                onWorkout: () => _openBuilder(item, isDiet: false),
                onMeal: () => _openBuilder(item, isDiet: true),
                onAccept: () => _respondPending(item, accept: true),
                onReject: () => _respondPending(item, accept: false),
                onEndRelation: () => _confirmAndUpdateStatus(
                  item,
                  nextStatus: 'ended',
                  title: 'پایان همکاری با شاگرد',
                  message:
                      'آیا مطمئن هستید می‌خواهید همکاری با «${item.athlete.displayName}» را پایان دهید؟',
                  confirmLabel: 'پایان همکاری',
                  successMessage: 'همکاری با شاگرد پایان یافت',
                ),
                onReactivate: () => _updateRelationStatus(
                  item,
                  'active',
                  'همکاری مجدداً فعال شد',
                ),
                onBlock: () => _confirmAndUpdateStatus(
                  item,
                  nextStatus: 'blocked',
                  title: 'مسدودسازی شاگرد',
                  message:
                      'آیا از مسدود کردن «${item.athlete.displayName}» اطمینان دارید؟ می‌توانید بعداً از بخش مسدودشده رفع مسدودیت کنید.',
                  confirmLabel: 'مسدودسازی',
                  successMessage: 'شاگرد مسدود شد',
                ),
                onUnblock: () => _updateRelationStatus(
                  item,
                  'active',
                  'رفع مسدودیت انجام شد و شاگرد فعال شد',
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );

    if (inShell) return content;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.surface,
        elevation: 0,
        title: Text(
          'مدیریت شاگردان',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
      ),
      body: content,
    );
  }
}

class _ClientRosterCard extends StatelessWidget {
  const _ClientRosterCard({
    required this.item,
    required this.onOpen360,
    required this.onChat,
    required this.onWorkout,
    required this.onMeal,
    required this.onAccept,
    required this.onReject,
    required this.onEndRelation,
    required this.onReactivate,
    required this.onBlock,
    required this.onUnblock,
  });

  final TrainerClientRosterItem item;
  final VoidCallback onOpen360;
  final VoidCallback onChat;
  final VoidCallback onWorkout;
  final VoidCallback onMeal;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback onEndRelation;
  final VoidCallback onReactivate;
  final VoidCallback onBlock;
  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final t = item.telemetry;
    final sub = item.activeSubscription;
    final ringColor = t.isExpiringSoon
        ? p.tone(TrainerTone.danger).fg
        : (t.needsAttention
            ? p.tone(TrainerTone.warning).fg
            : (item.status == 'active'
                ? p.tone(TrainerTone.success).fg
                : p.border));

    final (String statusLabel, TrainerTone statusTone) = switch (item.status) {
      'active' => ('فعال', TrainerTone.success),
      'pending' => ('در انتظار تأیید', TrainerTone.info),
      'ended' => ('پایان‌یافته', TrainerTone.neutral),
      'rejected' => ('ردشده', TrainerTone.danger),
      'blocked' => ('مسدودشده', TrainerTone.danger),
      _ => (item.status, TrainerTone.neutral),
    };

    return TrainerPanel(
      onTap: item.status == 'pending' ? null : onOpen360,
      borderColor: t.isExpiringSoon
          ? p.tone(TrainerTone.danger).border
          : (t.needsAttention ? p.tone(TrainerTone.warning).border : p.border),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TrainerAvatar(
                name: item.athlete.displayName,
                imageUrl: item.athlete.avatarUrl,
                size: 46,
                ringColor: ringColor,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.athlete.displayName,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        TrainerStatusPill(
                          label: statusLabel,
                          tone: statusTone,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (item.athlete.username != null)
                          '@${item.athlete.username}',
                        if (item.athlete.weight != null)
                          '${TrainerConsoleFormat.toPersianDigits(item.athlete.weight!.toStringAsFixed(1))} ک‌گ',
                        if (item.athlete.fitnessGoal != null)
                          TrainerConsoleFormat.goalLabel(
                            item.athlete.fitnessGoal,
                          ),
                      ].join(' · '),
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        color: p.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  LucideIcons.ellipsisVertical,
                  size: 18,
                  color: p.textSecondary,
                ),
                onSelected: (action) {
                  switch (action) {
                    case 'open':
                      onOpen360();
                    case 'end':
                      onEndRelation();
                    case 'reactivate':
                      onReactivate();
                    case 'block':
                      onBlock();
                    case 'unblock':
                      onUnblock();
                  }
                },
                itemBuilder: (_) => [
                  if (item.status != 'pending')
                    const PopupMenuItem(
                      value: 'open',
                      child: Text('پرونده ۳۶۰ درجه'),
                    ),
                  if (item.status == 'active')
                    const PopupMenuItem(
                      value: 'end',
                      child: Text('پایان همکاری'),
                    ),
                  if (item.status == 'ended' || item.status == 'rejected')
                    const PopupMenuItem(
                      value: 'reactivate',
                      child: Text('فعال‌سازی مجدد'),
                    ),
                  if (item.status == 'blocked')
                    const PopupMenuItem(
                      value: 'unblock',
                      child: Text('رفع مسدودیت'),
                    )
                  else
                    const PopupMenuItem(
                      value: 'block',
                      child: Text('مسدودسازی'),
                    ),
                ],
              ),
            ],
          ),

          if (item.status == 'active') ...[
            const SizedBox(height: 11),
            Row(
              children: [
                Text(
                  'پایبندی ۷ روزه: ٪${TrainerConsoleFormat.count(t.adherence7dPct)}',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                    fontFeatures: TrainerConsoleFormat.tabularFigures,
                  ),
                ),
                const Spacer(),
                Text(
                  'تمرین ${TrainerConsoleFormat.count(t.workoutDays7d)} روز · تغذیه ${TrainerConsoleFormat.count(t.foodDays7d)} روز',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11,
                    color: p.textTertiary,
                    fontFeatures: TrainerConsoleFormat.tabularFigures,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: (t.adherence7dPct / 100).clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: p.borderSubtle,
                valueColor: AlwaysStoppedAnimation<Color>(ringColor),
              ),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (sub != null && sub.daysLeft != null)
                  TrainerStatusPill(
                    label:
                        '${TrainerConsoleFormat.serviceLabel(sub.serviceType)} · ${TrainerConsoleFormat.count(sub.daysLeft!)} روز مانده',
                    tone: t.isExpiringSoon ? TrainerTone.danger : TrainerTone.info,
                    compact: true,
                  ),
                if (t.pendingCheckIns > 0)
                  TrainerStatusPill(
                    label:
                        '${TrainerConsoleFormat.count(t.pendingCheckIns)} چک‌این جدید',
                    tone: TrainerTone.violet,
                    compact: true,
                  ),
                if (t.daysInactive != null && t.daysInactive! >= 5)
                  TrainerStatusPill(
                    label:
                        '${TrainerConsoleFormat.count(t.daysInactive!)} روز غیرفعال',
                    tone: TrainerTone.warning,
                    compact: true,
                  ),
              ],
            ),
          ],

          if (item.pinnedNoteContent != null &&
              item.pinnedNoteContent!.isNotEmpty) ...[
            const SizedBox(height: 9),
            DecoratedBox(
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: p.borderSubtle),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Row(
                  children: [
                    Icon(LucideIcons.pin, size: 13, color: p.accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.pinnedNoteContent!,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
                          color: p.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 11),
          if (item.status == 'pending')
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onAccept,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.tone(TrainerTone.success).fg,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(LucideIcons.check, size: 15),
                    label: const Text(
                      'تأیید شاگردی',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onReject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.tone(TrainerTone.danger).fg,
                    side: BorderSide(color: p.tone(TrainerTone.danger).border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'رد درخواست',
                    style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onOpen360,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accentSoft,
                      foregroundColor: p.accent,
                      elevation: 0,
                      side: BorderSide(color: p.accentBorder),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(LucideIcons.userCog, size: 15),
                    label: const Text(
                      'پرونده ۳۶۰',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.outlined(
                  tooltip: 'برنامه تمرینی',
                  onPressed: onWorkout,
                  style: IconButton.styleFrom(
                    side: BorderSide(color: p.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: Icon(LucideIcons.dumbbell, size: 16, color: p.textPrimary),
                ),
                const SizedBox(width: 5),
                IconButton.outlined(
                  tooltip: 'برنامه غذایی',
                  onPressed: onMeal,
                  style: IconButton.styleFrom(
                    side: BorderSide(color: p.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: Icon(
                    LucideIcons.utensils,
                    size: 16,
                    color: p.tone(TrainerTone.success).fg,
                  ),
                ),
                const SizedBox(width: 5),
                IconButton.outlined(
                  tooltip: 'چت با شاگرد',
                  onPressed: onChat,
                  style: IconButton.styleFrom(
                    side: BorderSide(color: p.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: Icon(LucideIcons.messageCircle, size: 16, color: p.accent),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _AddStudentSheet extends StatefulWidget {
  const _AddStudentSheet();

  @override
  State<_AddStudentSheet> createState() => _AddStudentSheetState();
}

class _AddStudentSheetState extends State<_AddStudentSheet> {
  final TextEditingController _queryCtrl = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  String? _searchError;
  String? _addingId;
  List<Map<String, dynamic>> _results = <Map<String, dynamic>>[];
  Map<String, String> _relationStatuses = <String, String>{};

  @override
  void dispose() {
    _debounce?.cancel();
    _queryCtrl.dispose();
    super.dispose();
  }

  int _searchSeq = 0;

  Future<void> _runSearch(String q) async {
    final seq = ++_searchSeq;
    SafeSetState.call(this, () {
      _searching = true;
      _searchError = null;
    });
    try {
      final found = await UserSearchService().searchAthletes(q);
      if (seq != _searchSeq) return;
      final profile = await SimpleProfileService.getCurrentProfile();
      final trainerId = (profile?['id']?.toString()) ??
          GymBackend.instance.client.auth.currentUser?.id;
      final statuses = <String, String>{};
      if (trainerId != null && trainerId.isNotEmpty && found.isNotEmpty) {
        final clientIds = found
            .map((ath) => (ath['id'] as String?) ?? '')
            .where((id) => id.isNotEmpty)
            .toList();
        if (clientIds.isNotEmpty) {
          try {
            final relRows = await GymBackend.instance.client
                .from('trainer_clients')
                .select('client_id, status')
                .eq('trainer_id', trainerId)
                .inFilter('client_id', clientIds);
            for (final row in relRows as List<dynamic>) {
              final map = row as Map;
              final cid = map['client_id']?.toString() ?? '';
              final st = map['status']?.toString().toLowerCase() ?? '';
              if (cid.isNotEmpty && st.isNotEmpty) {
                statuses[cid] = st;
              }
            }
          } catch (_) {}
        }
      }
      if (seq != _searchSeq) return;
      SafeSetState.call(this, () {
        _results = found;
        _relationStatuses = statuses;
        _searching = false;
      });
    } catch (e) {
      if (seq != _searchSeq) return;
      SafeSetState.call(this, () {
        _searching = false;
        _searchError = 'خطا در جستجوی ورزشکاران. لطفاً دوباره تلاش کنید.';
      });
    }
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      SafeSetState.call(this, () {
        _results = <Map<String, dynamic>>[];
        _relationStatuses = <String, String>{};
        _searchError = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () => _runSearch(q));
  }

  Future<void> _addAthlete(Map<String, dynamic> athlete) async {
    final trainerId = GymBackend.instance.client.auth.currentUser?.id;
    final athleteId = (athlete['id'] as String?) ?? '';
    if (trainerId == null || athleteId.isEmpty) return;

    SafeSetState.call(this, () => _addingId = athleteId);
    try {
      await TrainerClientService().ensureActiveRelationship(
        trainerId: trainerId,
        clientId: athleteId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'شاگرد با موفقیت به فهرست شما اضافه شد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'خطا در افزودن شاگرد: $e',
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      SafeSetState.call(this, () => _addingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'افزودن شاگرد جدید',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'نام کاربری ورزشکار را جستجو کنید (حداقل ۲ کاراکتر)',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _queryCtrl,
            autofocus: true,
            onChanged: _onQueryChanged,
            decoration: InputDecoration(
              hintText: 'مثلاً: ali_fit',
              prefixIcon: const Icon(LucideIcons.search, size: 18),
              filled: true,
              fillColor: p.surfaceElevated,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.border),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_searching)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_searchError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  Text(
                    _searchError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12.5,
                      color: p.tone(TrainerTone.danger).fg,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => _runSearch(_queryCtrl.text.trim()),
                    child: const Text('تلاش مجدد'),
                  ),
                ],
              ),
            )
          else if (_results.isEmpty && _queryCtrl.text.trim().length >= 2)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'ورزشکاری با این مشخصات یافت نشد.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12.5,
                  color: p.textSecondary,
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _results.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: p.borderSubtle,
                ),
                itemBuilder: (_, idx) {
                  final ath = _results[idx];
                  final id = (ath['id'] as String?) ?? '';
                  final first = (ath['first_name'] as String?) ?? '';
                  final last = (ath['last_name'] as String?) ?? '';
                  final username = (ath['username'] as String?) ?? '';
                  final display =
                      '$first $last'.trim().isNotEmpty ? '$first $last'.trim() : username;
                  final relStatus = _relationStatuses[id];
                  final isAlreadyActive =
                      relStatus == 'active' || relStatus == 'accepted';
                  final isBlocked = relStatus == 'blocked';
                  final isPending = relStatus == 'pending';

                  Widget trailingWidget;
                  if (isAlreadyActive) {
                    trailingWidget = const TrainerStatusPill(
                      label: 'شاگرد فعال',
                      tone: TrainerTone.success,
                      compact: true,
                    );
                  } else if (isBlocked) {
                    trailingWidget = const TrainerStatusPill(
                      label: 'مسدودشده',
                      tone: TrainerTone.danger,
                      compact: true,
                    );
                  } else if (isPending) {
                    trailingWidget = const TrainerStatusPill(
                      label: 'در انتظار',
                      tone: TrainerTone.info,
                      compact: true,
                    );
                  } else {
                    trailingWidget = FilledButton(
                      onPressed: _addingId == id ? null : () => _addAthlete(ath),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _addingId == id
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'افزودن',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    );
                  }

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: TrainerAvatar(
                      name: display,
                      imageUrl: ath['avatar_url'] as String?,
                      size: 38,
                    ),
                    title: Text(
                      display,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '@$username',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        color: p.textSecondary,
                      ),
                    ),
                    trailing: trailingWidget,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
