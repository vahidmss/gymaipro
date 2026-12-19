import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/core/socket_service.dart';
import 'package:gymaipro/core/web_interaction.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/my_club/my_programs_screen.dart';
import 'package:gymaipro/my_club/screens/confidential_user_info_screen.dart';
import 'package:gymaipro/my_club/screens/my_club_today_tab.dart';
import 'package:gymaipro/my_club/screens/my_friends_screen.dart';
import 'package:gymaipro/my_club/screens/my_points_screen.dart';
import 'package:gymaipro/my_club/screens/my_wallet_screen.dart';
import 'package:gymaipro/my_club/widgets/athlete_check_in_sheet.dart';
import 'package:gymaipro/my_club/widgets/my_club_trainer_card.dart';
import 'package:gymaipro/my_club/widgets/unified_empty_state.dart';
import 'package:gymaipro/navigation/screens/main_navigation_screen.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_client_service.dart';
import 'package:gymaipro/utils/auth_helper.dart';
import 'package:gymaipro/utils/cache_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class MyClubMainScreen extends StatefulWidget {
  const MyClubMainScreen({
    super.key,
    this.initialTabIndex,
    this.tabRequestSeq = 0,
  });

  /// ۰=امروز، ۱=برنامه‌ها، ۲=مربی‌ها، ۳=دوستان، ۴=امتیازات، ۵=مالی، ۶=اطلاعات محرمانه
  final int? initialTabIndex;

  /// شمارنده افزایشی برای اطمینان از جابه‌جایی مجدد حتی پس از سوایپ دستی کاربر
  final int tabRequestSeq;

  @override
  State<MyClubMainScreen> createState() => _MyClubMainScreenState();
}

class _MyClubMainScreenState extends State<MyClubMainScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    final initialIndex = (widget.initialTabIndex ?? 0).clamp(0, 6);
    _tabController = TabController(
      length: 7,
      vsync: this,
      initialIndex: initialIndex,
    );
  }

  @override
  void didUpdateWidget(covariant MyClubMainScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex ||
        widget.tabRequestSeq != oldWidget.tabRequestSeq) {
      _applyInitialTab(widget.initialTabIndex);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      final args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      final initialTab =
          widget.initialTabIndex ??
          args?['initialTab'] as int? ??
          args?['initialTabIndex'] as int?;
      _applyInitialTab(initialTab);
      _isInitialized = true;
    }
  }

  void _applyInitialTab(int? tabIndex) {
    if (tabIndex == null) return;
    final index = tabIndex.clamp(0, _tabController.length - 1);
    if (_tabController.index == index) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _tabController.index != index) {
        _tabController.animateTo(index);
      }
    });
  }

  void _handleBack() {
    if (MainNavigationScreen.isShellActive) {
      MainNavigationScreen.leaveMyClubTab();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: t.bg,
        appBarTheme: AppTheme.pageAppBarTheme(
          context,
          backgroundColor: t.chrome,
        ),
      ),
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          systemOverlayStyle: context.systemOverlayStyle,
          backgroundColor: t.chrome,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(LucideIcons.arrowRight, color: t.textPrimary),
            tooltip: 'بازگشت',
            onPressed: _handleBack,
          ),
          title: Text(
            'باشگاه من',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          centerTitle: true,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(44),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Divider(height: 1, thickness: 1, color: t.borderSubtle),
                TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  indicator: UnderlineTabIndicator(
                    borderSide: BorderSide(color: t.accent, width: 2.5),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(2),
                    ),
                  ),
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: t.borderSubtle,
                  dividerHeight: 1,
                  labelColor: t.textPrimary,
                  unselectedLabelColor: t.textSecondary,
                  labelStyle: GymTypography.metaStrong,
                  unselectedLabelStyle: GymTypography.meta,
                  padding: EdgeInsets.symmetric(horizontal: 8.w),
                  labelPadding: EdgeInsets.symmetric(horizontal: 14.w),
                  tabs: const [
                    Tab(height: 42, text: 'امروز'),
                    Tab(height: 42, text: 'برنامه‌ها'),
                    Tab(height: 42, text: 'مربی‌ها'),
                    Tab(height: 42, text: 'دوستان'),
                    Tab(height: 42, text: 'امتیازات'),
                    Tab(height: 42, text: 'مالی'),
                    Tab(height: 42, text: 'محرمانه'),
                  ],
                ),
              ],
            ),
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          physics: WebInteraction.tabBarViewPhysics,
          children: [
            MyClubTodayTab(
              onJumpTab: (index) {
                if (index >= 0 && index < _tabController.length) {
                  _tabController.animateTo(index);
                }
              },
            ),
            const MyProgramsScreen(),
            const _MyTrainersTab(),
            const MyFriendsScreen(),
            const MyPointsScreen(),
            const MyWalletScreen(),
            const ConfidentialUserInfoScreen(embedded: true),
          ],
        ),
      ),
    );
  }
}

class _MyTrainersTab extends StatefulWidget {
  const _MyTrainersTab();

  @override
  State<_MyTrainersTab> createState() => _MyTrainersTabState();
}

class _MyTrainersTabState extends State<_MyTrainersTab> {
  final TrainerClientService _trainerClientService = TrainerClientService();
  bool _isLoading = true;
  List<Map<String, dynamic>> _trainers = <Map<String, dynamic>>[];
  StreamSubscription<Map<String, dynamic>>? _socketSub;

  @override
  void initState() {
    super.initState();
    _loadTrainers();
    _socketSub = SocketService.instance.eventStream
        .where((e) => e['event'] == 'trainer_changed')
        .listen((_) {
          if (mounted) unawaited(_loadTrainers());
        });
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    super.dispose();
  }

  int _statusSortOrder(String? status) => switch (status) {
    'active' => 0,
    'pending' => 1,
    _ => 2,
  };

  List<Map<String, dynamic>> _sortedTrainers(List<Map<String, dynamic>> raw) {
    final list = raw.map(Map<String, dynamic>.from).toList();
    list.sort((a, b) {
      final sa = _statusSortOrder(a['status'] as String?);
      final sb = _statusSortOrder(b['status'] as String?);
      if (sa != sb) return sa.compareTo(sb);
      final ca =
          DateTime.tryParse(a['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final cb =
          DateTime.tryParse(b['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return cb.compareTo(ca);
    });
    return list;
  }

  Future<void> _loadTrainers() async {
    final userId = await AuthHelper.getCurrentUserId();
    if (userId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    final cacheKey = 'trainers_screen_cache_$userId';
    final cached = await CacheService.getJsonList(cacheKey);
    if (cached != null && mounted) {
      setState(() {
        _trainers = _sortedTrainers(
          cached.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
        );
        _isLoading = false;
      });
    } else if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final trainers = await _trainerClientService.getClientTrainers(userId);
      final sorted = _sortedTrainers(trainers);
      await CacheService.setJson(cacheKey, sorted);
      if (mounted) {
        setState(() {
          _trainers = sorted;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        if (_trainers.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('خطا در دریافت لیست مربی‌ها'),
              backgroundColor: AppTheme.errorColor,
            ),
          );
        }
      }
    }
  }

  void _openChat(Map<String, dynamic> trainer) {
    final profile = trainer['trainer'] as Map<String, dynamic>?;
    final trainerId = profile?['id'] as String?;
    if (trainerId == null || trainerId.isEmpty) return;
    Navigator.pushNamed(
      context,
      '/chat',
      arguments: <String, dynamic>{
        'otherUserId': trainerId,
        'otherUserName': MyClubTrainerCard.displayNameFor(trainer),
      },
    );
  }

  void _openProfile(Map<String, dynamic> trainer) {
    final trainerId =
        trainer['trainer_id'] as String? ??
        (trainer['trainer'] as Map<String, dynamic>?)?['id'] as String?;
    if (trainerId == null || trainerId.isEmpty) return;
    Navigator.pushNamed(context, '/trainer-profile', arguments: trainerId);
  }

  Future<void> _endRelationship(Map<String, dynamic> trainer) async {
    final t = context.tokens;
    final name = MyClubTrainerCard.displayNameFor(trainer);
    final confirmed = await GymDialog.show<bool>(
      context: context,
      title: 'پایان رابطه',
      message:
          'رابطه با «$name» پایان می‌یابد. برنامه‌های قبلی در «برنامه‌های من» باقی می‌مانند.',
      icon: LucideIcons.userMinus,
      accentColor: t.danger.fg,
      cancelLabel: 'انصراف',
      onCancel: () => Navigator.pop(context, false),
      primaryLabel: 'پایان رابطه',
      onPrimary: () => Navigator.pop(context, true),
    );

    if (confirmed != true || !mounted) return;

    try {
      final trainerId =
          trainer['trainer_id']?.toString() ??
          (trainer['trainer'] as Map<String, dynamic>?)?['id']?.toString();
      final clientId =
          trainer['client_id']?.toString() ??
          await AuthHelper.getCurrentUserId();
      if (trainerId == null ||
          trainerId.isEmpty ||
          clientId == null ||
          clientId.isEmpty) {
        throw Exception('شناسه مربی یا کاربر یافت نشد');
      }
      await _trainerClientService.endRelationship(
        trainerId: trainerId,
        clientId: clientId,
      );
      await _loadTrainers();
      if (mounted) {
        final tokens = context.tokens;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'رابطه با $name پایان یافت',
              style: GymTypography.meta.copyWith(color: tokens.onAccent),
            ),
            backgroundColor: tokens.success.fg,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final tokens = context.tokens;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              GymErrorCopy.from(e),
              style: GymTypography.meta.copyWith(color: Colors.white),
            ),
            backgroundColor: tokens.danger.fg,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (_isLoading && _trainers.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: t.accent),
      );
    }

    if (_trainers.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadTrainers,
        color: t.accent,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.1),
            UnifiedEmptyState(
              icon: LucideIcons.userCheck,
              title: 'هنوز مربی‌ای ندارید',
              subtitle:
                  'مربی حرفه‌ای انتخاب کنید یا برنامهٔ شروع باشگاه را فعال کنید',
              actionText: 'جستجوی مربی',
              actionIcon: LucideIcons.search,
              onAction: () => Navigator.pushNamed(context, '/trainer-ranking'),
            ),
          ],
        ),
      );
    }

    final activeCount = _trainers.where((tr) => tr['status'] == 'active').length;

    return RefreshIndicator(
      onRefresh: _loadTrainers,
      color: t.accent,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 28.h),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مربی‌های من',
                      style: GymTypography.heading.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      '${GymNumbers.integer(activeCount)} مربی فعال از ${GymNumbers.integer(_trainers.length)}',
                      style: GymTypography.meta
                          .copyWith(color: t.textSecondary)
                          .tabular,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, '/trainer-ranking'),
                icon: Icon(LucideIcons.plus, size: 16, color: t.inkAccent),
                label: Text(
                  'مربی جدید',
                  style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          ..._trainers.map((trainer) {
            final isActive = trainer['status'] == 'active';
            final trainerProfile = trainer['trainer'] as Map<String, dynamic>?;
            final trainerId =
                (trainer['trainer_id'] as String?) ??
                (trainerProfile?['id'] as String?);
            final trainerName = MyClubTrainerCard.displayNameFor(trainer);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MyClubTrainerCard(
                  trainer: trainer,
                  onChat: () => _openChat(trainer),
                  onViewProfile: () => _openProfile(trainer),
                  onEndRelationship: () => _endRelationship(trainer),
                ),
                if (isActive && trainerId != null && trainerId.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(bottom: 12.h),
                    child: OutlinedButton.icon(
                      onPressed: () => AthleteCheckInSheet.show(
                        context,
                        trainerId: trainerId,
                        trainerName: trainerName,
                      ),
                      icon: Icon(
                        LucideIcons.clipboardCheck,
                        size: 16,
                        color: t.inkAccent,
                      ),
                      label: Text(
                        'ثبت چک‌این هفتگی و مشاهده بازخورد مربی',
                        style: GymTypography.metaStrong.copyWith(
                          color: t.inkAccent,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: t.accentBorder),
                        minimumSize: const Size.fromHeight(42),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }
}
