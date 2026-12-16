import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/my_club/models/program_activity_filter.dart';
import 'package:gymaipro/my_club/widgets/program_meal_activity_sheet.dart';
import 'package:gymaipro/my_club/widgets/program_workout_activity_sheet.dart';
import 'package:gymaipro/my_club/widgets/unified_empty_state.dart';
import 'package:gymaipro/payment/models/trainer_subscription.dart';
import 'package:gymaipro/payment/services/trainer_subscription_service.dart';
import 'package:gymaipro/payment/widgets/program_renewal_sheet.dart';
import 'package:gymaipro/profile/repositories/profile_repository.dart';
import 'package:gymaipro/services/active_meal_plan_service.dart';
import 'package:gymaipro/services/active_program_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/utils/auth_helper.dart';
import 'package:gymaipro/workout_log/services/beginner_starter_program_service.dart';
import 'package:gymaipro/workout_plan_builder/services/workout_program_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:gymaipro/core/backend_client.dart';

class MyProgramsScreen extends StatefulWidget {
  const MyProgramsScreen({super.key});

  @override
  State<MyProgramsScreen> createState() => _MyProgramsScreenState();
}

class _MyProgramsScreenState extends State<MyProgramsScreen> {
  final BackendClient _db = GymBackend.instance.client;
  final ActiveProgramService _active = ActiveProgramService();
  final ActiveMealPlanService _activeMealPlan = ActiveMealPlanService();
  final TrainerSubscriptionService _subscriptionService =
      TrainerSubscriptionService();

  bool _isLoading = true;
  List<Map<String, dynamic>> _programs = [];
  String? _activeProgramId;
  String? _activeMealPlanId;
  List<Map<String, dynamic>> _items = [];
  List<_PendingRequest> _pendingRequests = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    // حذف کش - همیشه از دیتابیس می‌خوانیم
    if (mounted) {
      setState(() => _isLoading = true);
    }
    try {
      final userId = await AuthHelper.getCurrentUserId();
      if (userId == null) {
        if (mounted) {
          setState(() {
            _programs = [];
            _activeProgramId = null;
            _isLoading = false;
          });
        }
        return;
      }

      final profile = await SimpleProfileService.getCurrentProfile();
      final profileId = (profile?['id'] as String?)?.trim();
      final effectiveUserId = (profileId != null && profileId.isNotEmpty)
          ? profileId
          : userId;

      final activeState = await _active.getActiveProgramState();
      _activeProgramId = activeState?['active_program_id'] as String?;
      _activeMealPlanId = await _activeMealPlan.getActiveMealPlanId();

      // starterهای قدیمی بدون sent_at را برای نمایش در لیست منتشر کن
      try {
        await WorkoutProgramService().ensureStarterPublished();
      } on Object catch (e) {
        debugPrint('ensureStarterPublished: $e');
      }
      try {
        await WorkoutProgramService().ensureSelfServiceAiPublished();
      } on Object catch (e) {
        debugPrint('ensureSelfServiceAiPublished: $e');
      }

      // بارگذاری برنامه‌های کاربر + اطلاعات مربی
      // فقط برنامه‌هایی که ارسال شده‌اند (sent_at != null) برای شاگرد قابل نمایش هستند
      List<dynamic> rows;
      try {
        rows = await _db
            .from('workout_programs')
            .select('''
              id, program_name, data, created_at, updated_at, trainer_id, sent_at, expiry_date,
              trainer:profiles!workout_programs_trainer_id_fkey(
                id, username, first_name, last_name, avatar_url
              )
            ''')
            .eq('user_id', effectiveUserId)
            .eq('is_deleted', false)
            .not('sent_at', 'is', null) // فقط برنامه‌های ارسال شده
            .order('created_at', ascending: false);
      } catch (e) {
        // اگر ستون sent_at وجود نداشت، بدون آن‌ها بخوانیم
        debugPrint('خطا در خواندن workout programs با sent_at: $e');
        debugPrint('تلاش برای خواندن بدون فیلتر sent_at...');
        try {
          rows = await _db
              .from('workout_programs')
              .select('''
                id, program_name, data, created_at, updated_at, trainer_id, expiry_date,
                trainer:profiles!workout_programs_trainer_id_fkey(
                  id, username, first_name, last_name, avatar_url
                )
              ''')
              .eq('user_id', effectiveUserId)
              .eq('is_deleted', false)
              .order('created_at', ascending: false);
        } catch (e2) {
          debugPrint('خطا در خواندن workout programs: $e2');
          rows = [];
        }
      }

      final List<Map<String, dynamic>> items = [];
      for (final row in rows) {
        final r = Map<String, dynamic>.from(row as Map);
        final createdAt = DateTime.tryParse(r['created_at']?.toString() ?? '');
        final isStarterProgram =
            BeginnerStarterProgramService.isStarterProgramData(r['data']);

        // خواندن expiry_date — برنامهٔ مبتدی رایگان منقضی نمی‌شود
        DateTime? expiryDate;
        if (!isStarterProgram) {
          if (r['expiry_date'] != null) {
            expiryDate = DateTime.tryParse(r['expiry_date'] as String);
          } else if (createdAt != null) {
            expiryDate = createdAt.add(const Duration(days: 33));
          }
        }

        final bool isExpired =
            !isStarterProgram &&
            (expiryDate != null
                ? DateTime.now().isAfter(expiryDate)
                : (createdAt != null &&
                      DateTime.now().difference(createdAt).inDays > 45));

        DateTime? sentAt;
        if (r['sent_at'] != null) {
          sentAt = DateTime.tryParse(r['sent_at'].toString());
        }

        items.add({
          'id': r['id'],
          'program_name': r['program_name'] ?? 'بدون نام',
          'created_at': createdAt,
          'sent_at': sentAt,
          'data': r['data'],
          'trainer': r['trainer'],
          'isExpired': isExpired,
          'expiry_date': expiryDate,
        });
      }

      if (mounted) {
        setState(() {
          _programs = items;
          // _isLoading را اینجا false نمی‌کنیم - باید تا انتهای لود شدن همه داده‌ها صبر کنیم
        });
      }

      // بارگذاری برنامه‌های رژیمی کاربر + اطلاعات مربی
      // فقط برنامه‌هایی که ارسال شده‌اند (sent_at != null) برای شاگرد قابل نمایش هستند
      // ابتدا meal plans را بدون join می‌خوانیم تا از خطای ambiguous relationship جلوگیری کنیم
      List<dynamic> mealPlanRows;
      try {
        mealPlanRows = await _db
            .from('meal_plans')
            .select(
              'id, plan_name, data, created_at, updated_at, user_id, trainer_id, sent_at, expiry_date',
            )
            .eq('user_id', effectiveUserId)
            .not('sent_at', 'is', null) // فقط برنامه‌های ارسال شده
            .order('created_at', ascending: false);
      } catch (e) {
        // اگر ستون sent_at یا trainer_id وجود نداشت، بدون آن‌ها بخوانیم
        debugPrint('خطا در خواندن meal plans با trainer_id/sent_at: $e');
        debugPrint('تلاش برای خواندن بدون فیلتر sent_at...');
        try {
          mealPlanRows = await _db
              .from('meal_plans')
              .select(
                'id, plan_name, data, created_at, updated_at, user_id, trainer_id',
              )
              .eq('user_id', effectiveUserId)
              .order('created_at', ascending: false);
        } catch (e2) {
          debugPrint('خطا در خواندن meal plans: $e2');
          try {
            mealPlanRows = await _db
                .from('meal_plans')
                .select('id, plan_name, data, created_at, updated_at, user_id')
                .eq('user_id', effectiveUserId)
                .order('created_at', ascending: false);
          } catch (e3) {
            debugPrint('خطا در خواندن meal plans: $e3');
            mealPlanRows = [];
          }
        }
      }

      // خواندن پروفایل کاربر فعلی برای نمایش "خودم" در صورت نیاز
      Map<String, dynamic>? currentUserProfile;
      try {
        currentUserProfile = await SimpleProfileService.getCurrentProfile();
      } catch (e) {
        debugPrint('خطا در خواندن پروفایل کاربر فعلی: $e');
      }

      final trainerIds = <String>{};
      for (final row in mealPlanRows) {
        final trainerId = (row as Map)['trainer_id'] as String?;
        if (trainerId != null && trainerId.isNotEmpty) {
          trainerIds.add(trainerId);
        }
      }

      final trainerProfilesMap = trainerIds.isEmpty
          ? <String, Map<String, dynamic>>{}
          : await ProfileRepository.instance.fetchProfilesByIdsMap(
              trainerIds.toList(),
            );

      // اگر trainer_id وجود داشت، اطلاعات مربی را از batch map بخوانیم
      final List<Map<String, dynamic>> mealPlanItems = [];
      for (final row in mealPlanRows) {
        final r = Map<String, dynamic>.from(row as Map);
        final trainerId = r['trainer_id'] as String?;
        final planUserId = r['user_id'] as String?;

        Map<String, dynamic>? trainer;
        if (trainerId != null && trainerId.isNotEmpty) {
          trainer = trainerProfilesMap[trainerId];
        } else if (planUserId == userId && currentUserProfile != null) {
          trainer = currentUserProfile;
        }

        // خواندن expiry_date
        DateTime? expiryDate;
        if (r['expiry_date'] != null) {
          expiryDate = DateTime.tryParse(r['expiry_date'] as String);
        } else {
          // اگر expiry_date وجود نداشت، از created_at یا sent_at محاسبه کن
          final createdAtStr = r['created_at'] as String?;
          final sentAtStr = r['sent_at'] as String?;
          DateTime? baseDate;
          if (sentAtStr != null) {
            baseDate = DateTime.tryParse(sentAtStr);
          } else if (createdAtStr != null) {
            baseDate = DateTime.tryParse(createdAtStr);
          }
          if (baseDate != null) {
            expiryDate = baseDate.add(const Duration(days: 33));
          }
        }

        DateTime? sentAt;
        if (r['sent_at'] != null) {
          sentAt = DateTime.tryParse(r['sent_at'].toString());
        }

        mealPlanItems.add({
          'id': r['id'],
          'plan_name': r['plan_name'] ?? 'برنامه رژیمی',
          'created_at': r['created_at'],
          'sent_at': sentAt,
          'trainer': trainer,
          'expiry_date': expiryDate,
        });
      }

      if (mounted) {
        setState(() {
          // ساخت لیست یکپارچه برای نمایش
          final unified = <Map<String, dynamic>>[];
          // Workout programs
          for (final p in _programs) {
            final String programId = p['id'] as String;
            final bool isActive = _activeProgramId == programId;
            final bool isExpired = p['isExpired'] as bool? ?? false;
            final trainer = p['trainer'] as Map<String, dynamic>?;
            final trainerName = _formatTrainerName(trainer);

            final createdAt = p['created_at'] as DateTime?;
            final sentAt = p['sent_at'] as DateTime?;
            final labels = _ProgramCardLabels.resolve(
              p['program_name'] as String,
              trainerName,
            );
            unified.add({
              'type': 'workout',
              'id': programId,
              'title': labels.title,
              'trainerLine': labels.trainerLine,
              'isActive': isActive,
              'isExpired': isExpired,
              'expiry_date': p['expiry_date'],
              'created_at': createdAt,
              'sent_at': sentAt,
              'session_days': ProgramActivityFilter.extractWorkoutSessionDays(
                p['data'],
              ).toList(),
            });
          }
          // Meal plans
          for (final mp in mealPlanItems) {
            final trainer = mp['trainer'] as Map<String, dynamic>?;
            final trainerName = _formatTrainerName(trainer);
            final String mealPlanId = mp['id'] as String;
            final bool isActive = _activeMealPlanId == mealPlanId;

            final rawPlanName = (mp['plan_name'] as String?) ?? '';
            final labels = _ProgramCardLabels.resolve(rawPlanName, trainerName);
            final createdAt = mp['created_at'] != null
                ? DateTime.tryParse(mp['created_at'].toString())
                : null;
            final sentAt = mp['sent_at'] as DateTime?;
            unified.add({
              'type': 'diet',
              'id': mealPlanId,
              'title': labels.title,
              'trainerLine': labels.trainerLine,
              'isActive': isActive,
              'expiry_date': mp['expiry_date'],
              'created_at': createdAt,
              'sent_at': sentAt,
            });
          }

          _items = unified;
          _isLoading = false;
        });
      }

      // بارگذاری درخواست‌های در انتظار (اشتراک‌ها با profile_id ذخیره می‌شوند)
      await _loadPendingRequests(effectiveUserId);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _items = []; // در صورت خطا، لیست را خالی می‌کنیم
        });
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'خطا در بارگذاری برنامه‌ها: $e',
              style: const TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  ProgramActivityFilter _activityFilterForItem(Map<String, dynamic> it) {
    final createdAt = it['created_at'] as DateTime?;
    final sentAt = it['sent_at'] as DateTime?;
    final expiry = it['expiry_date'] as DateTime?;
    final fromCandidates = [sentAt, createdAt].whereType<DateTime>().toList();
    final validFrom = ProgramActivityFilter.dateOnly(
      fromCandidates.isEmpty
          ? DateTime.now().subtract(const Duration(days: 90))
          : fromCandidates.reduce((a, b) => a.isBefore(b) ? a : b),
    );
    final validTo = ProgramActivityFilter.dateOnly(expiry ?? DateTime.now());
    return ProgramActivityFilter(
      programId: it['id'] as String,
      validFrom: validFrom,
      validTo: validTo,
      sessionDays: ProgramActivityFilter.sessionDaysFrom(it['session_days']),
    );
  }

  String _formatTrainerName(Map<String, dynamic>? trainer) {
    if (trainer == null) return 'آزمایشی';
    final fullName =
        '${trainer['first_name'] ?? ''} ${trainer['last_name'] ?? ''}'.trim();
    if (fullName.isNotEmpty) return fullName;
    final username = trainer['username']?.toString().trim();
    if (username != null && username.isNotEmpty) return username;
    return 'آزمایشی';
  }

  Future<void> _loadPendingRequests(String userId) async {
    try {
      final subscriptions = await _subscriptionService.getUserSubscriptions(
        userId,
      );
      final pendingSubs = subscriptions.where((sub) {
        if (sub.isCancelled || sub.isExpired) return false;
        return sub.programStatus == ProgramStatus.notStarted;
      }).toList();

      final trainerIds = pendingSubs
          .map((sub) => sub.trainerId)
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();

      final trainerProfilesMap = trainerIds.isEmpty
          ? <String, Map<String, dynamic>>{}
          : await ProfileRepository.instance.fetchProfilesByIdsMap(
              trainerIds,
              columns: 'first_name, last_name, username, avatar_url',
            );

      final pending = <_PendingRequest>[];

      for (final sub in pendingSubs) {
        final profile = trainerProfilesMap[sub.trainerId];
        final trainerName = profile == null
            ? ''
            : ProfileRepository.instance.displayNameFromMap(
                profile,
                fallback: '',
              );

        pending.add(
          _PendingRequest(
            subscriptionId: sub.id,
            serviceType: sub.serviceType,
            serviceTypeText: sub.serviceTypeText,
            trainerName: trainerName.isEmpty ? 'مربی' : trainerName,
            purchaseDate: sub.purchaseDate,
            status: sub.status,
            programStatus: sub.programStatus,
          ),
        );
      }

      if (mounted) {
        setState(() => _pendingRequests = pending);
      }
    } catch (e) {
      debugPrint('خطا در بارگذاری درخواست‌های در انتظار: $e');
    }
  }

  Future<void> _activateProgram(String programId) async {
    final ok = await _active.setActiveProgram(programId);
    if (!ok || !mounted) return;

    StarterProgramActivationResult? starterEnrollment;
    try {
      starterEnrollment = await BeginnerStarterProgramService()
          .enrollIfStarterProgram(programId);
    } catch (e) {
      debugPrint('خطا در ثبت شاگردی GymAI برای برنامه مبتدی: $e');
    }

    setState(() {
      _activeProgramId = programId;
      for (final item in _items) {
        if (item['type'] == 'workout' && item['id'] == programId) {
          item['isActive'] = true;
        } else if (item['type'] == 'workout') {
          item['isActive'] = false;
        }
      }
    });

    if (!mounted) return;

    if (starterEnrollment != null) {
      final msg = BeginnerStarterProgramService.enrollmentDialogMessage(
        trainerName: starterEnrollment.trainerDisplayName,
        isNewAiStudent: starterEnrollment.isNewAiStudent,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            msg,
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: AppTheme.successColor,
          duration: const Duration(seconds: 5),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'برنامه فعال شد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: AppTheme.successColor,
        ),
      );
    }
  }

  Future<void> _deactivateProgram() async {
    final ok = await _active.clearActiveProgram();
    if (ok && mounted) {
      // فقط state را به‌روزرسانی می‌کنیم بدون reload کامل
      setState(() {
        _activeProgramId = null;
        // به‌روزرسانی وضعیت در _items
        for (final item in _items) {
          if (item['type'] == 'workout') {
            item['isActive'] = false;
          }
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'برنامه تمرینی غیرفعال شد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: AppTheme.fatColor,
        ),
      );
    }
  }

  void _goToWorkoutLog() {
    Navigator.pushNamed(context, '/workout-log');
  }

  Future<void> _renewProgram(String programId) async {
    final renewed = await showProgramRenewalSheet(
      context,
      programId: programId,
      onRenewed: () {
        if (mounted) {
          unawaited(_loadData());
        }
      },
    );
    if ((renewed ?? false) && mounted) {
      await _loadData();
    }
  }

  Future<void> _activateMealPlan(String mealPlanId) async {
    final ok = await _activeMealPlan.setActiveMealPlan(mealPlanId);
    if (ok && mounted) {
      // فقط state را به‌روزرسانی می‌کنیم بدون reload کامل
      setState(() {
        _activeMealPlanId = mealPlanId;
        // به‌روزرسانی وضعیت در _items
        for (final item in _items) {
          if (item['type'] == 'diet' && item['id'] == mealPlanId) {
            item['isActive'] = true;
          } else if (item['type'] == 'diet') {
            item['isActive'] = false;
          }
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'برنامه رژیمی فعال شد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: AppTheme.successColor,
        ),
      );
    }
  }

  Future<void> _deactivateMealPlan() async {
    final ok = await _activeMealPlan.clearActiveMealPlan();
    if (ok && mounted) {
      // فقط state را به‌روزرسانی می‌کنیم بدون reload کامل
      setState(() {
        _activeMealPlanId = null;
        // به‌روزرسانی وضعیت در _items
        for (final item in _items) {
          if (item['type'] == 'diet') {
            item['isActive'] = false;
          }
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'برنامه رژیمی غیرفعال شد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: AppTheme.fatColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPending = _pendingRequests.isNotEmpty;
    final hasItems = _items.isNotEmpty;
    final hasContent = hasPending || hasItems;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.goldColor),
              )
            : !hasContent
            ? RefreshIndicator(
                onRefresh: _loadData,
                color: AppTheme.goldColor,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: MediaQuery.of(context).size.height * 0.1),
                    UnifiedEmptyState(
                      icon: LucideIcons.folderSearch,
                      title: 'هنوز برنامه‌ای ندارید',
                      subtitle:
                          'از مربی واقعی برنامه بگیرید یا در کمتر از یک دقیقه با مربی هوشمند جیم‌آی برنامه‌تان را بسازید',
                      actionText: 'ساخت برنامه با مربی هوشمند',
                      actionIcon: LucideIcons.sparkles,
                      onAction: () => Navigator.pushNamed(context, '/coach'),
                    ),
                    SizedBox(height: 8.h),
                    Center(
                      child: TextButton.icon(
                        onPressed: () =>
                            Navigator.pushNamed(context, '/trainer-ranking'),
                        icon: const Icon(LucideIcons.search, size: 16),
                        label: const Text('جستجوی مربی واقعی'),
                      ),
                    ),
                  ],
                ),
              )
            : ListView.builder(
                padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 28.h),
                itemCount: _programsListItemCount(hasPending, hasItems),
                itemBuilder: (context, index) =>
                    _buildProgramsListItem(index, hasPending, hasItems),
              ),
      ),
    );
  }

  int _programsListItemCount(bool hasPending, bool hasItems) {
    var count = 0;
    if (hasPending) {
      count += 1;
      if (hasItems) count += 1;
    }
    if (hasItems) count += _items.length;
    return count;
  }

  Widget _buildProgramsListItem(int index, bool hasPending, bool hasItems) {
    var cursor = index;
    if (hasPending) {
      if (cursor == 0) return _buildPendingSection();
      cursor--;
      if (hasItems) {
        if (cursor == 0) return SizedBox(height: 16.h);
        cursor--;
      }
    }
    return _buildProgramItemCard(_items[cursor]);
  }

  Widget _buildProgramItemCard(Map<String, dynamic> it) {
    if (it['type'] == 'workout') {
      return _ProgramCard(
        programName: it['title'] as String,
        trainerLine: it['trainerLine'] as String?,
        programId: it['id'] as String,
        isActive: (it['isActive'] as bool?) ?? false,
        isExpired: (it['isExpired'] as bool?) ?? false,
        expiryDate: it['expiry_date'] as DateTime?,
        onActivate: () => _activateProgram(it['id'] as String),
        onDeactivate: _deactivateProgram,
        onOpen: _goToWorkoutLog,
        onRenew: () => unawaited(_renewProgram(it['id'] as String)),
        onPreview: () => ProgramWorkoutActivitySheet.show(
          context,
          programTitle: it['title'] as String,
          filter: _activityFilterForItem(it),
          onOpenWorkoutLog: _goToWorkoutLog,
        ),
      );
    }
    return _DietPlanCard(
      planName: it['title'] as String,
      trainerLine: it['trainerLine'] as String?,
      mealPlanId: it['id'] as String,
      isActive: (it['isActive'] as bool?) ?? false,
      expiryDate: it['expiry_date'] as DateTime?,
      onActivate: () => _activateMealPlan(it['id'] as String),
      onDeactivate: _deactivateMealPlan,
      onOpen: () => Navigator.pushNamed(
        context,
        '/meal-log',
        arguments: it['id'] as String,
      ),
      onPreview: () => ProgramMealActivitySheet.show(
        context,
        planTitle: it['title'] as String,
        filter: _activityFilterForItem(it),
        onOpenMealLog: () => Navigator.pushNamed(
          context,
          '/meal-log',
          arguments: it['id'] as String,
        ),
      ),
    );
  }

  Widget _buildPendingSection() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: EdgeInsets.all(6.w),
              decoration: BoxDecoration(
                color: AppTheme.fatColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Icon(
                LucideIcons.clock,
                color: AppTheme.fatColor,
                size: 16.sp,
              ),
            ),
            SizedBox(width: 8.w),
            Text(
              'درخواست‌های در انتظار',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 15.sp,
                fontWeight: FontWeight.w700,
                color: context.textColor,
              ),
            ),
            const Spacer(),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
              decoration: BoxDecoration(
                color: AppTheme.fatColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Text(
                '${_pendingRequests.length}',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.fatColor,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        ..._pendingRequests.map((req) => _PendingRequestCard(request: req)),
      ],
    );
  }
}

class _PendingRequest {
  const _PendingRequest({
    required this.subscriptionId,
    required this.serviceType,
    required this.serviceTypeText,
    required this.trainerName,
    required this.purchaseDate,
    required this.status,
    required this.programStatus,
  });
  final String subscriptionId;
  final TrainerServiceType serviceType;
  final String serviceTypeText;
  final String trainerName;
  final DateTime purchaseDate;
  final TrainerSubscriptionStatus status;
  final ProgramStatus programStatus;
}

class _PendingRequestCard extends StatelessWidget {
  const _PendingRequestCard({required this.request});
  final _PendingRequest request;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final daysSincePurchase = DateTime.now()
        .difference(request.purchaseDate)
        .inDays;

    IconData serviceIcon;
    Color serviceColor;
    switch (request.serviceType) {
      case TrainerServiceType.training:
        serviceIcon = LucideIcons.dumbbell;
        serviceColor = AppTheme.fatColor;
      case TrainerServiceType.diet:
        serviceIcon = LucideIcons.salad;
        serviceColor = Colors.purple;
      case TrainerServiceType.consulting:
        serviceIcon = LucideIcons.headphones;
        serviceColor = AppTheme.carbsColor;
      case TrainerServiceType.package:
        serviceIcon = LucideIcons.package2;
        serviceColor = AppTheme.goldColor;
    }

    String statusText;
    Color statusColor;
    IconData statusIcon;
    if (request.programStatus == ProgramStatus.notStarted) {
      statusText = 'در انتظار آماده‌سازی توسط مربی';
      statusColor = AppTheme.fatColor;
      statusIcon = LucideIcons.clock;
    } else if (request.programStatus == ProgramStatus.inProgress) {
      statusText = 'مربی در حال آماده‌سازی';
      statusColor = AppTheme.carbsColor;
      statusIcon = LucideIcons.loader;
    } else {
      statusText = 'در حال پردازش';
      statusColor = AppTheme.darkGreySeparator;
      statusIcon = LucideIcons.clock;
    }

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: isDark ? context.cardColor : AppTheme.darkTextColor,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: statusColor.withValues(alpha: 0.08),
            blurRadius: 12.r,
            offset: Offset(0, 4.h),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: serviceColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Icon(
                        serviceIcon,
                        color: serviceColor,
                        size: 20.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            request.serviceTypeText,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w700,
                              color: context.textColor,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            'مربی: ${request.trainerName}',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12.sp,
                              color: context.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildDaysBadge(daysSincePurchase, isDark),
                  ],
                ),
                SizedBox(height: 14.h),
                _buildProgressBar(statusColor, isDark, context),
                SizedBox(height: 12.h),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(statusIcon, color: statusColor, size: 16.sp),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          statusText,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDaysBadge(int days, bool isDark) {
    String text;
    if (days == 0) {
      text = 'امروز';
    } else if (days == 1) {
      text = 'دیروز';
    } else {
      text = '$days روز پیش';
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: isDark
            ? AppTheme.darkTextColor.withValues(alpha: 0.08)
            : AppTheme.darkGreySeparator.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 10.sp,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.grey[400] : Colors.grey[600],
        ),
      ),
    );
  }

  Widget _buildProgressBar(Color color, bool isDark, BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            _buildProgressStep(
              label: 'پرداخت',
              isCompleted: true,
              color: const Color(0xFF4CAF50),
              isDark: isDark,
              context: context,
            ),
            Expanded(
              child: Container(
                height: 2,
                color: const Color(0xFF4CAF50).withValues(alpha: 0.5),
              ),
            ),
            _buildProgressStep(
              label: 'آماده‌سازی',
              isCompleted: false,
              isActive: true,
              color: AppTheme.fatColor,
              isDark: isDark,
              context: context,
            ),
            Expanded(
              child: Container(
                height: 2,
                color: isDark ? Colors.grey[700]! : Colors.grey[300]!,
              ),
            ),
            _buildProgressStep(
              label: 'ارسال',
              isCompleted: false,
              color: AppTheme.darkGreySeparator,
              isDark: isDark,
              context: context,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProgressStep({
    required String label,
    required bool isCompleted,
    required Color color,
    required bool isDark,
    required BuildContext context,
    bool isActive = false,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20.w,
          height: 20.w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isCompleted
                ? color
                : isActive
                ? color.withValues(alpha: 0.2)
                : (isDark ? Colors.grey[700] : Colors.grey[300]),
            border: isActive ? Border.all(color: color, width: 2) : null,
          ),
          child: isCompleted
              ? Icon(
                  LucideIcons.check,
                  color: AppTheme.darkTextColor,
                  size: 12.sp,
                )
              : null,
        ),
        SizedBox(height: 4.h),
        Text(
          label,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 9.sp,
            fontWeight: isActive || isCompleted
                ? FontWeight.w700
                : FontWeight.w500,
            color: isCompleted || isActive
                ? color
                : (isDark ? Colors.grey[500] : Colors.grey[500]),
          ),
        ),
      ],
    );
  }
}

/// عنوان کارت بدون تکرار «برنامه تمرینی/رژیمی» (نوع روی چیپ نمایش داده می‌شود).
class _ProgramCardLabels {
  const _ProgramCardLabels({required this.title, this.trainerLine});

  final String title;
  final String? trainerLine;

  static _ProgramCardLabels resolve(String rawName, String trainerName) {
    final trainer = _normalizeTrainer(trainerName);
    final cleaned = _cleanProgramName(rawName);

    if (cleaned.isEmpty || _isGenericProgramLabel(cleaned)) {
      return _ProgramCardLabels(title: trainer);
    }
    if (_isSameLabel(cleaned, trainer)) {
      return _ProgramCardLabels(title: trainer);
    }
    return _ProgramCardLabels(title: cleaned, trainerLine: trainer);
  }

  static String _normalizeTrainer(String name) {
    final t = name.trim().replaceFirst(RegExp(r'^مربی:\s*'), '');
    if (t.isEmpty || t == '—') return 'آزمایشی';
    return t;
  }

  static bool _isGenericProgramLabel(String s) {
    final n = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return n == 'بدون نام' ||
        n == 'برنامه رژیمی' ||
        n == 'برنامه تمرینی' ||
        n == 'برنامه غذایی';
  }

  static bool _isSameLabel(String a, String b) {
    return a.trim().toLowerCase() == b.trim().toLowerCase();
  }

  static String _cleanProgramName(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';

    for (final prefix in ['برنامه تمرینی', 'برنامه رژیمی', 'برنامه غذایی']) {
      if (s.startsWith(prefix)) {
        s = s.substring(prefix.length).trim();
        if (s.startsWith('-') ||
            s.startsWith('–') ||
            s.startsWith('—') ||
            s.startsWith(':') ||
            s.startsWith('،')) {
          s = s.substring(1).trim();
        }
      }
    }

    s = s.replaceAll(
      RegExp(r'\s*[-–—:،]\s*\d{4}[/.\-]\d{1,2}[/.\-]\d{1,2}\s*$'),
      '',
    );
    s = s.replaceAll(
      RegExp(r'\s*[-–—:،]\s*\d{1,2}[/.\-]\d{1,2}[/.\-]\d{4}\s*$'),
      '',
    );

    final parts = s
        .split(RegExp(r'\s*[-–—]\s*'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length > 1) {
      for (final part in parts) {
        if (!_looksLikeDate(part) && !_isGenericProgramLabel(part)) {
          return part;
        }
      }
    }

    return s.trim();
  }

  static bool _looksLikeDate(String s) {
    return RegExp(r'^\d{4}[/.\-]\d{1,2}[/.\-]\d{1,2}$').hasMatch(s) ||
        RegExp(r'^\d{1,2}[/.\-]\d{1,2}[/.\-]\d{4}$').hasMatch(s);
  }
}

class _ProgramCard extends StatelessWidget {
  const _ProgramCard({
    required this.programName,
    required this.programId,
    required this.isActive,
    required this.isExpired,
    required this.expiryDate,
    required this.onActivate,
    required this.onDeactivate,
    required this.onOpen,
    required this.onRenew,
    required this.onPreview,
    this.trainerLine,
  });
  final String programName;
  final String? trainerLine;
  final String programId;
  final bool isActive;
  final bool isExpired;
  final DateTime? expiryDate;
  final VoidCallback onActivate;
  final VoidCallback onDeactivate;
  final VoidCallback onOpen;
  final VoidCallback onRenew;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(
              color: isExpired
                  ? AppTheme.errorColor.withValues(alpha: 0.38)
                  : context.separatorColor,
            ),
          ),
          child: Opacity(
            opacity: 1,
            child: Padding(
              padding: EdgeInsets.all(18.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onPreview,
                      borderRadius: BorderRadius.circular(12.r),
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 4.h),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    programName,
                                    style: TextStyle(
                                      color: context.textColor,
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w900,
                                      fontFamily: AppTheme.fontFamily,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const _TypeChip(
                                  icon: LucideIcons.dumbbell,
                                  label: 'تمرینی',
                                  color: Color(0xFF7EC8FF),
                                ),
                                const SizedBox(width: 8),
                                _buildStatusBadge(),
                              ],
                            ),
                            if (trainerLine != null) ...[
                              SizedBox(height: 8.h),
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.user,
                                    size: 15.sp,
                                    color: context.textSecondary,
                                  ),
                                  SizedBox(width: 6.w),
                                  Expanded(
                                    child: Text(
                                      trainerLine!,
                                      style: TextStyle(
                                        color: context.textSecondary,
                                        fontSize: 12.sp,
                                        fontFamily: AppTheme.fontFamily,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (expiryDate != null) ...[
                              SizedBox(height: 8.h),
                              Builder(
                                builder: (context) {
                                  final now = DateTime.now();
                                  final difference = expiryDate!.difference(
                                    now,
                                  );
                                  final daysRemaining = difference.inDays;

                                  String text;
                                  if (daysRemaining < 0) {
                                    text = 'اعتبار منقضی شده';
                                  } else if (daysRemaining == 0) {
                                    text = 'در دسترس تا امروز';
                                  } else {
                                    text =
                                        'در دسترس تا $daysRemaining روز دیگر';
                                  }

                                  return Row(
                                    children: [
                                      Icon(
                                        LucideIcons.calendar,
                                        size: 14.sp,
                                        color: isExpired
                                            ? AppTheme.errorColor
                                            : context.textSecondary,
                                      ),
                                      SizedBox(width: 6.w),
                                      Expanded(
                                        child: Text(
                                          text,
                                          style: TextStyle(
                                            color: isExpired
                                                ? AppTheme.errorColor
                                                : context.textSecondary,
                                            fontSize: 11.sp,
                                            fontFamily: AppTheme.fontFamily,
                                            fontWeight: isExpired
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ],
                            SizedBox(height: 10.h),
                            _PreviewHistoryChip(
                              label: isExpired
                                  ? 'مشاهده لاگ‌های این برنامه'
                                  : 'مشاهده اجرا و تاریخچه',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 14.h),
                  if (isExpired)
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: AppTheme.errorColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: AppTheme.errorColor.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.info,
                            color: AppTheme.errorColor,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'تمدید برنامه‌ای که قبلاً صادر شده نصف قیمت است.',
                              style: TextStyle(
                                color: AppTheme.errorColor,
                                fontSize: 12.sp,
                                fontFamily: AppTheme.fontFamily,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (!isExpired) ...[
                    SizedBox(height: 14.h),
                    // کلید خاموش/روشن
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 9.h,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppTheme.goldColor.withValues(alpha: 0.08)
                            : context.surfaceElevated,
                        borderRadius: BorderRadius.circular(13.r),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34.w,
                            height: 34.w,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? AppTheme.goldColor.withValues(alpha: 0.16)
                                  : context.cardColor,
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Icon(
                              isActive
                                  ? LucideIcons.circleCheck
                                  : LucideIcons.pause,
                              size: 18.sp,
                              color: isActive
                                  ? AppTheme.goldColor
                                  : context.textSecondary,
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isActive
                                      ? 'برنامه فعال است'
                                      : 'برنامه متوقف است',
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    color: context.textColor,
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 2.h),
                                Text(
                                  isActive
                                      ? 'جلسه بعدی آماده ثبت است'
                                      : 'برای شروع ثبت تمرین، فعالش کنید',
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    color: context.textSecondary,
                                    fontSize: 10.5.sp,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // LTR تا در RTL ظاهر خاموش/روشن برعکس نشود
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Switch(
                              value: isActive,
                              onChanged: (value) =>
                                  value ? onActivate() : onDeactivate(),
                              activeThumbColor: AppTheme.onGoldColor,
                              activeTrackColor: AppTheme.goldColor,
                              inactiveThumbColor: context.textSecondary,
                              inactiveTrackColor: context.separatorColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 12.h),
                    // دکمه ثبت تمرین
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: isActive ? onOpen : onActivate,
                        icon: Icon(
                          isActive ? LucideIcons.play : LucideIcons.power,
                        ),
                        label: Text(
                          isActive ? 'شروع ثبت تمرین' : 'فعال‌سازی برنامه',
                          style: const TextStyle(
                            fontFamily: AppTheme.fontFamily,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.goldColor,
                          foregroundColor: AppTheme.onGoldColor,
                          minimumSize: Size.fromHeight(48.h),
                          padding: EdgeInsets.symmetric(vertical: 13.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (isExpired) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: onPreview,
                        icon: const Icon(LucideIcons.calendarDays, size: 18),
                        label: const Text(
                          'مشاهده لاگ‌های قبلی',
                          style: TextStyle(fontFamily: AppTheme.fontFamily),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.goldColor,
                          side: BorderSide(
                            color: AppTheme.goldColor.withValues(alpha: 0.55),
                          ),
                          minimumSize: Size.fromHeight(46.h),
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: onRenew,
                        icon: const Icon(LucideIcons.refreshCw),
                        label: const Text(
                          'تمدید با ۵۰٪',
                          style: TextStyle(fontFamily: AppTheme.fontFamily),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red[700],
                          foregroundColor: AppTheme.darkTextColor,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBadge() {
    final String label = isActive ? 'فعال' : 'غیرفعال';
    final Color color = isActive
        ? AppTheme.successColor
        : AppTheme.darkTextSecondary;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5.sp,
          fontWeight: FontWeight.bold,
          fontFamily: AppTheme.fontFamily,
        ),
      ),
    );
  }
}

class _PreviewHistoryChip extends StatelessWidget {
  const _PreviewHistoryChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: AppTheme.goldColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: AppTheme.goldColor.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        children: [
          Icon(
            LucideIcons.calendarDays,
            size: 16.sp,
            color: AppTheme.goldColor,
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: AppTheme.darkGold,
              ),
            ),
          ),
          Icon(
            LucideIcons.chevronLeft,
            size: 16.sp,
            color: AppTheme.goldColor.withValues(alpha: 0.8),
          ),
        ],
      ),
    );
  }
}

class _DietPlanCard extends StatelessWidget {
  const _DietPlanCard({
    required this.planName,
    required this.mealPlanId,
    required this.isActive,
    required this.expiryDate,
    required this.onActivate,
    required this.onDeactivate,
    required this.onOpen,
    required this.onPreview,
    this.trainerLine,
  });
  final String planName;
  final String? trainerLine;
  final String mealPlanId;
  final bool isActive;
  final DateTime? expiryDate;
  final VoidCallback onActivate;
  final VoidCallback onDeactivate;
  final VoidCallback onOpen;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isExpired = expiryDate != null && DateTime.now().isAfter(expiryDate!);

    return Stack(
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: isExpired
                  ? AppTheme.errorColor.withValues(alpha: 0.5)
                  : isDark
                  ? Colors.grey[700]!
                  : AppTheme.lightDividerColor.withValues(alpha: 0.5),
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? AppTheme.veryDarkBackground.withValues(alpha: 0.25)
                    : AppTheme.goldColor.withValues(alpha: 0.08),
                blurRadius: 8.r,
                offset: Offset(0.w, 4.h),
              ),
            ],
          ),
          child: Opacity(
            opacity: isExpired ? 0.5 : 1.0,
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onPreview,
                      borderRadius: BorderRadius.circular(12.r),
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 4.h),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    planName,
                                    style: TextStyle(
                                      color: context.textColor,
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: AppTheme.fontFamily,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const _TypeChip(
                                  icon: LucideIcons.salad,
                                  label: 'رژیمی',
                                  color: Color(0xFFFFC069),
                                ),
                                const SizedBox(width: 8),
                                _buildStatusBadge(),
                              ],
                            ),
                            if (trainerLine != null) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.user,
                                    size: 16.sp,
                                    color: isDark
                                        ? Colors.grey[400]
                                        : AppTheme.lightTextSecondary
                                              .withValues(alpha: 0.6),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      trainerLine!,
                                      style: TextStyle(
                                        color: context.textSecondary,
                                        fontSize: 12.sp,
                                        fontFamily: AppTheme.fontFamily,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (expiryDate != null) ...[
                    const SizedBox(height: 8),
                    Builder(
                      builder: (context) {
                        final now = DateTime.now();
                        final difference = expiryDate!.difference(now);
                        final daysRemaining = difference.inDays;

                        String text;
                        if (daysRemaining < 0) {
                          text = 'اعتبار منقضی شده';
                        } else if (daysRemaining == 0) {
                          text = 'در دسترس تا امروز';
                        } else {
                          text = 'در دسترس تا $daysRemaining روز دیگر';
                        }

                        return Row(
                          children: [
                            Icon(
                              LucideIcons.calendar,
                              size: 14.sp,
                              color: isExpired
                                  ? AppTheme.errorColor
                                  : isDark
                                  ? Colors.grey[400]
                                  : AppTheme.lightTextSecondary.withValues(
                                      alpha: 0.6,
                                    ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              text,
                              style: TextStyle(
                                color: isExpired
                                    ? AppTheme.errorColor
                                    : context.textSecondary,
                                fontSize: 11.sp,
                                fontFamily: AppTheme.fontFamily,
                                fontWeight: isExpired
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  // کلید خاموش/روشن
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'وضعیت برنامه',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            color: context.textColor,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Switch(
                          value: isActive,
                          onChanged: (value) {
                            if (value) {
                              onActivate();
                            } else {
                              onDeactivate();
                            }
                          },
                          activeThumbColor: AppTheme.onGoldColor,
                          activeTrackColor: AppTheme.goldColor,
                          inactiveThumbColor: AppTheme.darkGreySeparator,
                          inactiveTrackColor: AppTheme.darkGreySeparator
                              .withValues(alpha: 0.3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // دکمه ثبت تغذیه
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: isActive ? onOpen : null,
                      icon: Icon(
                        isActive ? LucideIcons.utensils : LucideIcons.lock,
                      ),
                      label: Text(
                        isActive ? 'ثبت تغذیه' : 'برنامه غیرفعال است',
                        style: const TextStyle(fontFamily: AppTheme.fontFamily),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isActive
                            ? AppTheme.goldColor
                            : AppTheme.darkGreySeparator.withValues(alpha: 0.5),
                        foregroundColor: isActive
                            ? AppTheme.onGoldColor
                            : Colors.grey[700],
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        disabledBackgroundColor: AppTheme.darkGreySeparator
                            .withValues(alpha: 0.3),
                        disabledForegroundColor: Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // نمایش قفل بزرگ وقتی اعتبار تموم شد
        if (isExpired)
          Positioned.fill(
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppTheme.veryDarkBackground.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Center(
                child: Icon(
                  LucideIcons.lock,
                  size: 64.sp,
                  color: AppTheme.darkTextColor.withValues(alpha: 0.9),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStatusBadge() {
    final String label = isActive ? 'فعال' : 'غیرفعال';
    final Color color = isActive
        ? AppTheme.goldColor
        : AppTheme.darkGreySeparator;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12.sp,
          fontWeight: FontWeight.bold,
          fontFamily: AppTheme.fontFamily,
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.icon,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              fontFamily: AppTheme.fontFamily,
            ),
          ),
        ],
      ),
    );
  }
}
