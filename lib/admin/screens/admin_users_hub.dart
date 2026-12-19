import 'dart:async';
import 'package:flutter/material.dart';
import 'package:gymaipro/admin/console/admin_safety_dialogs.dart';
import 'package:gymaipro/admin/models/admin_console_models.dart';
import 'package:gymaipro/admin/screens/admin_trainer_clients_screen.dart';
import 'package:gymaipro/admin/services/admin_console_service.dart';
import 'package:gymaipro/admin/services/admin_service.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/profile/models/user_profile.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Unified People & Relationships Console:
/// 0 = Paginated Users + User 360 Inspector (with Ban/Role/Wallet/Subs/Audit)
/// 1 = Trainer-Client Relationships
/// 2 = User Subscriptions Manager (surfaces orphaned AdminService capability)
class AdminUsersHub extends StatefulWidget {
  const AdminUsersHub({
    super.key,
    this.initialSubTab = 0,
    this.tabRequestSeq = 0,
    this.onDataChanged,
  });

  final int initialSubTab;
  final int tabRequestSeq;
  final VoidCallback? onDataChanged;

  @override
  State<AdminUsersHub> createState() => _AdminUsersHubState();
}

class _AdminUsersHubState extends State<AdminUsersHub>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialSubTab.clamp(0, 2),
    );
  }

  @override
  void didUpdateWidget(covariant AdminUsersHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubTab != oldWidget.initialSubTab ||
        widget.tabRequestSeq != oldWidget.tabRequestSeq) {
      _tabController.animateTo(widget.initialSubTab.clamp(0, 2));
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(bottom: BorderSide(color: p.border)),
          ),
          child: TabBar(
            controller: _tabController,
            labelColor: p.accent,
            unselectedLabelColor: p.textSecondary,
            indicatorColor: p.accent,
            labelStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
            unselectedLabelStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
            tabs: const [
              Tab(text: 'کاربران و پرونده ۳۶۰'),
              Tab(text: 'روابط مربی و شاگرد'),
              Tab(text: 'اشتراک‌ها'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _PaginatedUsersTab(onChanged: widget.onDataChanged),
              AdminTrainerClientsScreen(onDataChanged: widget.onDataChanged),
              _AdminSubscriptionsTab(onChanged: widget.onDataChanged),
            ],
          ),
        ),
      ],
    );
  }
}

class _PaginatedUsersTab extends StatefulWidget {
  const _PaginatedUsersTab({this.onChanged});

  final VoidCallback? onChanged;

  @override
  State<_PaginatedUsersTab> createState() => _PaginatedUsersTabState();
}

class _PaginatedUsersTabState extends State<_PaginatedUsersTab> {
  final AdminService _adminService = AdminService();
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;

  static const int _pageSize = 25;
  int _page = 0;
  int _requestSeq = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  String _roleFilter = 'all';
  List<UserProfile> _users = <UserProfile>[];

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
    final seq = ++_requestSeq;
    final targetPage = reset ? 0 : _page;
    if (reset) {
      SafeSetState.call(this, () {
        _loading = true;
        _error = null;
        _page = 0;
        _hasMore = true;
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      SafeSetState.call(this, () => _loadingMore = true);
    }

    try {
      final batch = await _adminService.getAllUsers(
        limit: _pageSize,
        offset: targetPage * _pageSize,
        searchQuery: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
        roleFilter: _roleFilter == 'all' ? null : _roleFilter,
      );
      if (seq != _requestSeq) return;
      SafeSetState.call(this, () {
        if (reset) {
          _users = batch;
        } else {
          _users = <UserProfile>[..._users, ...batch];
        }
        _page = targetPage + 1;
        _hasMore = batch.length >= _pageSize;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (e) {
      if (seq != _requestSeq) return;
      SafeSetState.call(this, () {
        _loading = false;
        _loadingMore = false;
        _error = GymErrorCopy.from(e);
      });
    }
  }

  void _onSearchChanged(String _) {
    SafeSetState.call(this, () {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _load(reset: true));
  }

  Future<void> _openUser360(UserProfile user) async {
    final userId = user.id;
    if (userId == null || userId.isEmpty) return;
    final mutated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TrainerConsolePalette.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AdminUser360Sheet(userId: userId),
    );
    if (mutated == true) {
      await _load(reset: true);
      widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: _onSearchChanged,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              color: p.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: 'جستجو بر اساس نام، نام کاربری یا شماره موبایل...',
              prefixIcon: const Icon(LucideIcons.search, size: 18),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(LucideIcons.x, size: 16),
                      onPressed: () {
                        _searchCtrl.clear();
                        _load(reset: true);
                      },
                    )
                  : null,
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
            selected: _roleFilter,
            onSelected: (v) {
              SafeSetState.call(this, () => _roleFilter = v);
              _load(reset: true);
            },
            options: const [
              TrainerFilterOption(value: 'all', label: 'همه نقش‌ها'),
              TrainerFilterOption(value: 'athlete', label: 'ورزشکاران', tone: TrainerTone.info),
              TrainerFilterOption(value: 'trainer', label: 'مربیان', tone: TrainerTone.brand),
              TrainerFilterOption(value: 'admin', label: 'ادمین‌ها', tone: TrainerTone.danger),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Column(
              children: [
                TrainerSkeletonBox(height: 78, radius: 14),
                SizedBox(height: 8),
                TrainerSkeletonBox(height: 78, radius: 14),
              ],
            )
          else if (_error != null && _users.isEmpty)
            TrainerEmptyPanel(
              icon: LucideIcons.wifiOff,
              title: 'خطا در بارگذاری کاربران',
              subtitle: _error!,
              actionLabel: 'تلاش مجدد',
              onAction: () => _load(reset: true),
            )
          else if (_users.isEmpty)
            const TrainerEmptyPanel(
              icon: LucideIcons.users,
              title: 'کاربری یافت نشد',
              subtitle: 'عبارت جستجو یا فیلتر نقش را تغییر دهید.',
            )
          else ...[
            for (final user in _users) ...[
              _UserRowCard(
                user: user,
                onTap: () => _openUser360(user),
              ),
              const SizedBox(height: 8),
            ],
            if (_hasMore)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: OutlinedButton.icon(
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
                        : 'بارگذاری کاربران بیشتر (${TrainerConsoleFormat.count(_users.length)} نمایش داده‌شده)',
                    style: const TextStyle(fontFamily: AppTheme.fontFamily),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _UserRowCard extends StatelessWidget {
  const _UserRowCard({required this.user, required this.onTap});

  final UserProfile user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final display = user.fullName.trim().isNotEmpty
        ? user.fullName.trim()
        : user.username;
    final (String roleLabel, TrainerTone roleTone) = switch (user.role) {
      'admin' => ('ادمین', TrainerTone.danger),
      'trainer' => ('مربی', TrainerTone.brand),
      _ => ('ورزشکار', TrainerTone.info),
    };

    return TrainerPanel(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          TrainerAvatar(name: display, imageUrl: user.avatarUrl, size: 42),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  display,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (user.username.isNotEmpty) '@${user.username}',
                    if (user.phoneNumber != null && user.phoneNumber!.isNotEmpty)
                      user.phoneNumber!,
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
          TrainerStatusPill(label: roleLabel, tone: roleTone, compact: true),
          const SizedBox(width: 6),
          Icon(LucideIcons.chevronLeft, size: 16, color: p.textTertiary),
        ],
      ),
    );
  }
}

class _AdminUser360Sheet extends StatefulWidget {
  const _AdminUser360Sheet({required this.userId});

  final String userId;

  @override
  State<_AdminUser360Sheet> createState() => _AdminUser360SheetState();
}

class _AdminUser360SheetState extends State<_AdminUser360Sheet> {
  bool _loading = true;
  bool _mutating = false;
  bool _didMutate = false;
  String? _error;
  AdminUser360Detail? _detail;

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
      final d = await AdminConsoleService.instance.getUser360(widget.userId);
      SafeSetState.call(this, () {
        _detail = d;
        _loading = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _error = 'خطا در دریافت پرونده ۳۶۰ درجه کاربر';
        _loading = false;
      });
    }
  }

  Future<void> _toggleBan() async {
    final d = _detail;
    if (d == null || _mutating) return;
    final nextBan = !d.isBanned;

    if (nextBan) {
      final typed = await showAdminTypeToConfirmDialog(
        context,
        title: 'مسدودسازی حساب ${d.displayName}',
        description:
            'با مسدودسازی، دسترسی کاربر به اپلیکیشن قطع می‌شود و در گزارش ممیزی ثبت خواهد شد.',
        keyword: 'مسدود',
        confirmLabel: 'ادامه',
      );
      if (!typed || !mounted) return;
    }

    final reason = await showAdminReasonDialog(
      context,
      title: nextBan ? 'ثبت دلیل مسدودسازی' : 'ثبت دلیل رفع مسدودیت',
      description: 'این دلیل به صورت دائمی در گزارش ممیزی ثبت می‌شود.',
      confirmLabel: nextBan ? 'مسدود کردن کاربر' : 'رفع مسدودیت',
      destructive: nextBan,
    );
    if (reason == null || !mounted) return;

    SafeSetState.call(this, () => _mutating = true);
    try {
      await AdminConsoleService.instance.moderateUser(
        userId: d.id,
        isBanned: nextBan,
        reason: reason,
      );
      _didMutate = true;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextBan ? 'کاربر با موفقیت مسدود شد' : 'مسدودیت کاربر برداشته شد',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(GymErrorCopy.from(e))),
      );
    } finally {
      SafeSetState.call(this, () => _mutating = false);
    }
  }

  String _roleLabelFa(String role) {
    return switch (role) {
      'admin' => 'ادمین',
      'trainer' => 'مربی',
      _ => 'ورزشکار',
    };
  }

  Future<void> _changeRole(String nextRole) async {
    final d = _detail;
    if (d == null || _mutating || d.role == nextRole) return;

    if (nextRole == 'admin') {
      final typed = await showAdminTypeToConfirmDialog(
        context,
        title: 'ارتقا به نقش ادمین کل',
        description:
            'ارتقای ${d.displayName} به نقش ادمین، دسترسی کامل مدیریتی و مالی به کل پلتفرم می‌دهد!',
        keyword: 'ادمین',
        confirmLabel: 'تأیید ارتقا',
      );
      if (!typed || !mounted) return;
    }

    final reason = await showAdminReasonDialog(
      context,
      title: 'تغییر نقش به ${_roleLabelFa(nextRole)}',
      description: 'دلیل تغییر سطح دسترسی این کاربر را ثبت کنید.',
      confirmLabel: 'اعمال تغییر نقش',
      destructive: nextRole == 'admin',
    );
    if (reason == null || !mounted) return;

    SafeSetState.call(this, () => _mutating = true);
    try {
      await AdminConsoleService.instance.moderateUser(
        userId: d.id,
        role: nextRole,
        reason: reason,
      );
      _didMutate = true;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('نقش کاربر به ${_roleLabelFa(nextRole)} تغییر یافت'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(GymErrorCopy.from(e))),
      );
    } finally {
      SafeSetState.call(this, () => _mutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_didMutate);
      },
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => Directionality(
          textDirection: TextDirection.rtl,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null || _detail == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: TrainerErrorPanel(
                          message: _error ?? 'خطا',
                          onRetry: _load,
                        ),
                      ),
                    )
                  : _buildBody(p, _detail!, scrollCtrl),
        ),
      ),
    );
  }

  Widget _buildBody(
    TrainerConsolePalette p,
    AdminUser360Detail d,
    ScrollController scrollCtrl,
  ) {
    return ListView(
      controller: scrollCtrl,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Row(
          children: [
            TrainerAvatar(name: d.displayName, imageUrl: d.avatarUrl, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d.displayName,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    '${d.username != null ? '@${d.username} · ' : ''}${d.phone ?? ''}',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            TrainerStatusPill(
              label: d.isBanned ? 'مسدودشده' : 'فعال',
              tone: d.isBanned ? TrainerTone.danger : TrainerTone.success,
            ),
          ],
        ),
        const SizedBox(height: 14),

        TrainerResponsiveGrid(
          mobileColumns: 2,
          children: [
            TrainerMetricCard(
              label: 'موجودی کیف پول',
              value: TrainerConsoleFormat.tomanFromRial(
                d.walletBalanceRial ?? 0,
                withUnit: false,
              ),
              icon: LucideIcons.wallet,
              tone: d.walletFrozen ? TrainerTone.danger : TrainerTone.success,
              caption: d.walletFrozen ? 'کیف پول مسدود' : 'تومان',
            ),
            TrainerMetricCard(
              label: d.role == 'trainer' ? 'درآمد مربی' : 'اشتراک و خرید',
              value: d.role == 'trainer'
                  ? TrainerConsoleFormat.tomanFromRial(
                      d.trainerBalanceRial ?? 0,
                      withUnit: false,
                    )
                  : TrainerConsoleFormat.count(d.orders.length),
              icon: d.role == 'trainer'
                  ? LucideIcons.award
                  : LucideIcons.shoppingBag,
              tone: TrainerTone.brand,
              caption: d.role == 'trainer'
                  ? '${TrainerConsoleFormat.count(d.trainerActiveClients)} شاگرد فعال'
                  : '${TrainerConsoleFormat.count(d.subscriptions.length)} اشتراک AI',
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Safe Moderation Actions (disabled on admin's own account)
        if (!d.isSystem) ...[
          const TrainerSectionHeader(
            title: 'کنترل دسترسی و نقش کاربر',
            subtitle: 'تمام تغییرات با دلیل اجباری در ممیزی ثبت می‌شوند',
            icon: LucideIcons.shield,
          ),
          const SizedBox(height: 10),
          if (d.id == GymBackend.instance.client.auth.currentUser?.id)
            TrainerPanel(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(LucideIcons.info, size: 16, color: p.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'حساب فعلی خودتان قابل تغییر نقش یا مسدودسازی نیست.',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['athlete', 'trainer', 'admin'].map((r) {
                final active = d.role == r;
                return ChoiceChip(
                  selected: active,
                  label: Text(
                    _roleLabelFa(r),
                    style: const TextStyle(fontFamily: AppTheme.fontFamily),
                  ),
                  onSelected: _mutating || active ? null : (_) => _changeRole(r),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _mutating ? null : _toggleBan,
              style: FilledButton.styleFrom(
                backgroundColor: d.isBanned
                    ? p.tone(TrainerTone.success).fg
                    : p.tone(TrainerTone.danger).fg,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              icon: Icon(
                d.isBanned ? LucideIcons.userCheck : LucideIcons.ban,
                size: 16,
              ),
              label: Text(
                d.isBanned ? 'رفع مسدودیت کاربر' : 'مسدودسازی حساب کاربر',
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],

        if (d.audits.isNotEmpty) ...[
          const TrainerSectionHeader(
            title: 'سابقه ممیزی این کاربر',
            icon: LucideIcons.scrollText,
          ),
          const SizedBox(height: 8),
          TrainerPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < d.audits.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.borderSubtle),
                  ListTile(
                    dense: true,
                    title: Text(
                      d.audits[i].summary,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '${d.audits[i].actorName} · ${d.audits[i].reason ?? ''} · ${TrainerConsoleFormat.relativeTime(d.audits[i].createdAt)}',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _AdminSubscriptionsTab extends StatefulWidget {
  const _AdminSubscriptionsTab({this.onChanged});

  final VoidCallback? onChanged;

  @override
  State<_AdminSubscriptionsTab> createState() => _AdminSubscriptionsTabState();
}

class _AdminSubscriptionsTabState extends State<_AdminSubscriptionsTab> {
  final AdminService _adminService = AdminService();
  final Set<String> _busyIds = <String>{};
  int _requestSeq = 0;
  bool _loading = true;
  String? _error;
  String _status = 'all';
  List<Map<String, dynamic>> _subs = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final seq = ++_requestSeq;
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _adminService.getAllSubscriptions(
        statusFilter: _status == 'all' ? null : _status,
      );
      if (seq != _requestSeq) return;
      SafeSetState.call(this, () {
        _subs = list;
        _loading = false;
      });
    } catch (e) {
      if (seq != _requestSeq) return;
      SafeSetState.call(this, () {
        _loading = false;
        _error = GymErrorCopy.from(e);
      });
    }
  }

  Future<void> _extend(Map<String, dynamic> sub) async {
    final id = (sub['id'] as String?) ?? '';
    if (id.isEmpty || _busyIds.contains(id)) return;
    final reason = await showAdminReasonDialog(
      context,
      title: 'تمدید ۳۰ روزه اشتراک',
      description: '۳۰ روز به تاریخ انقضای این اشتراک اضافه می‌شود.',
      confirmLabel: 'تمدید ۳۰ روز',
    );
    if (reason == null || !mounted) return;
    SafeSetState.call(this, () => _busyIds.add(id));
    try {
      final ok = await _adminService.extendSubscription(id, 30);
      if (!mounted) return;
      if (ok) {
        await AdminConsoleService.instance.recordAudit(
          module: 'users',
          action: 'SUBSCRIPTION_EXTENDED',
          targetType: 'subscription',
          targetId: id,
          summary: 'تمدید ۳۰ روزه اشتراک کاربر',
          reason: reason,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('اشتراک به مدت ۳۰ روز تمدید شد')),
          );
        }
        await _load();
        widget.onChanged?.call();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمدید اشتراک انجام نشد')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(GymErrorCopy.from(e))),
        );
      }
    } finally {
      SafeSetState.call(this, () => _busyIds.remove(id));
    }
  }

  Future<void> _cancel(Map<String, dynamic> sub) async {
    final id = (sub['id'] as String?) ?? '';
    if (id.isEmpty || _busyIds.contains(id)) return;
    final reason = await showAdminReasonDialog(
      context,
      title: 'لغو اشتراک کاربر',
      description: 'این اشتراک غیرفعال می‌شود و در گزارش ممیزی ثبت خواهد شد.',
      confirmLabel: 'لغو اشتراک',
      destructive: true,
    );
    if (reason == null || !mounted) return;
    SafeSetState.call(this, () => _busyIds.add(id));
    try {
      final ok = await _adminService.cancelSubscription(id);
      if (!mounted) return;
      if (ok) {
        await AdminConsoleService.instance.recordAudit(
          module: 'users',
          action: 'SUBSCRIPTION_CANCELLED',
          severity: 'warning',
          targetType: 'subscription',
          targetId: id,
          summary: 'لغو اشتراک کاربر',
          reason: reason,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('اشتراک لغو شد')),
          );
        }
        await _load();
        widget.onChanged?.call();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لغو اشتراک انجام نشد')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(GymErrorCopy.from(e))),
        );
      }
    } finally {
      SafeSetState.call(this, () => _busyIds.remove(id));
    }
  }

  String _subStatusFa(String? s) {
    return switch (s) {
      'active' => 'فعال',
      'expired' => 'منقضی',
      'cancelled' => 'لغوشده',
      _ => s ?? '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          TrainerFilterStrip(
            selected: _status,
            onSelected: (v) {
              SafeSetState.call(this, () => _status = v);
              _load();
            },
            options: const [
              TrainerFilterOption(value: 'all', label: 'همه'),
              TrainerFilterOption(value: 'active', label: 'فعال', tone: TrainerTone.success),
              TrainerFilterOption(value: 'expired', label: 'منقضی', tone: TrainerTone.warning),
              TrainerFilterOption(value: 'cancelled', label: 'لغوشده', tone: TrainerTone.danger),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            const TrainerSkeletonBox(height: 120, radius: 14)
          else if (_error != null && _subs.isEmpty)
            TrainerEmptyPanel(
              icon: LucideIcons.wifiOff,
              title: 'خطا در بارگذاری اشتراک‌ها',
              subtitle: _error!,
              actionLabel: 'تلاش مجدد',
              onAction: _load,
            )
          else if (_subs.isEmpty)
            const TrainerEmptyPanel(
              icon: LucideIcons.sparkles,
              title: 'اشتراکی یافت نشد',
              subtitle: 'اشتراک‌های فعال و گذشته کاربران اینجا مدیریت می‌شوند.',
            )
          else
            for (final sub in _subs) ...[
              Builder(
                builder: (context) {
                  final subId = (sub['id'] as String?) ?? '';
                  final busy = _busyIds.contains(subId);
                  return TrainerPanel(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                ((sub['user'] as Map?)?['username'] as String?) ??
                                    (sub['user_id'] as String? ?? 'کاربر'),
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            TrainerStatusPill(
                              label: _subStatusFa(sub['status'] as String?),
                              tone: sub['status'] == 'active'
                                  ? TrainerTone.success
                                  : TrainerTone.neutral,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'پلن: ${sub['plan_id'] ?? sub['type'] ?? '—'} · انقضا: ${TrainerConsoleFormat.jalaliDate(DateTime.tryParse('${sub['expiry_date'] ?? ''}'))}',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11.5,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: busy ? null : () => _extend(sub),
                                child: const Text(
                                  'تمدید ۳۰ روز',
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: busy || sub['status'] == 'cancelled'
                                    ? null
                                    : () => _cancel(sub),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: p.tone(TrainerTone.danger).fg,
                                ),
                                child: const Text(
                                  'لغو اشتراک',
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}
