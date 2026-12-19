import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/admin/screens/admin_dashboard_screen.dart';
import 'package:gymaipro/academy/models/article.dart';
import 'package:gymaipro/academy/screens/academy_main_screen.dart';
import 'package:gymaipro/academy/screens/article_detail_screen.dart';
import 'package:gymaipro/achievements/screens/achievements_screen.dart';
import 'package:gymaipro/ai/screens/ai_programs_screen.dart';
import 'package:gymaipro/auth/screens/smart_auth_screen.dart';
import 'package:gymaipro/auth/services/auth_state_service.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/chat/screens/chat_main_screen.dart';
import 'package:gymaipro/chat/screens/chat_screen.dart';
import 'package:gymaipro/dashboard/screens/dashboard_screen.dart';
import 'package:gymaipro/dashboard/screens/program_type_selection_screen.dart';
import 'package:gymaipro/features/coach/navigation/coach_home_route.dart';
import 'package:gymaipro/features/coach_chat/navigation/coach_chat_route.dart';
import 'package:gymaipro/features/live_workout/navigation/live_workout_route.dart';
import 'package:gymaipro/features/legal/navigation/legal_routes.dart';
import 'package:gymaipro/features/product_experience/navigation/form_guidance_route.dart';
import 'package:gymaipro/features/product_experience/navigation/program_modify_route.dart';
import 'package:gymaipro/features/product_experience/navigation/recovery_route.dart';
import 'package:gymaipro/features/workout_today/navigation/workout_today_route.dart';
import 'package:gymaipro/meal_log/screens/meal_log_screen.dart';
import 'package:gymaipro/meal_plan_builder/screens/meal_plan_builder_screen.dart';
import 'package:gymaipro/models/exercise.dart';
import 'package:gymaipro/models/food.dart';
import 'package:gymaipro/my_club/index.dart';
import 'package:gymaipro/navigation/navigation.dart';
import 'package:gymaipro/navigation/navigation_guard.dart';
import 'package:gymaipro/navigation/utils/app_role.dart';
import 'package:gymaipro/notification/screens/notification_settings_screen.dart';
import 'package:gymaipro/notification/screens/notifications_screen.dart';
import 'package:gymaipro/notification/screens/private_message_notification_settings_screen.dart';
import 'package:gymaipro/payment/index.dart';
import 'package:gymaipro/payment/screens/wallet_charge_screen.dart';
import 'package:gymaipro/profile/screens/profile_screen.dart';
import 'package:gymaipro/screens/exercise_detail_screen.dart';
import 'package:gymaipro/screens/exercises/exercise_list_screen.dart';
import 'package:gymaipro/academy/screens/music_favorites_screen.dart';
import 'package:gymaipro/screens/favorite_foods_screen.dart';
import 'package:gymaipro/screens/food_detail_screen.dart';
import 'package:gymaipro/screens/food_list_screen.dart';
import 'package:gymaipro/referral/screens/referral_guide_screen.dart';
import 'package:gymaipro/screens/offline_screen.dart';
import 'package:gymaipro/screens/route_not_found_screen.dart';
import 'package:gymaipro/screens/settings_screen.dart';
import 'package:gymaipro/screens/welcome_screen.dart';
import 'package:gymaipro/store/screens/store_screen.dart';
import 'package:gymaipro/services/connectivity_service.dart';
import 'package:gymaipro/services/backend_reachability_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/trainer_dashboard/screens/client_management/client_management_screen.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_dashboard_screen.dart';
import 'package:gymaipro/trainer_dashboard/trainer_desk_tabs.dart';
import 'package:gymaipro/profile/models/user_profile.dart';
import 'package:gymaipro/ranking/screens/leaderboard_screen.dart';
import 'package:gymaipro/trainer_channel/screens/trainer_channel_manage_screen.dart';
import 'package:gymaipro/trainer_channel/screens/trainer_channel_screen.dart';
import 'package:gymaipro/trainer_ranking/screens/trainer_detail_screen.dart';
import 'package:gymaipro/trainer_ranking/screens/trainer_ranking_screen.dart';
import 'package:gymaipro/trainer_ranking/services/trainer_ranking_service.dart';
import 'package:gymaipro/user_profile/screens/user_profile_screen.dart';
import 'package:gymaipro/workout_log/screens/workout_log_screen.dart';
import 'package:gymaipro/workout_plan_builder/screens/workout_program_builder_screen.dart';
import 'package:gymaipro/core/backend_client.dart';

class RouteService {
  static bool _isProfileUsernameValid(String? username) {
    if (username == null) return false;
    if (username.isEmpty) return false;
    if (username.startsWith('user_')) return false;
    return true;
  }

  static Future<bool> _isProfileCompleteForCurrentUser() async {
    try {
      final profile = await SimpleProfileService.getCurrentProfile();
      if (profile == null) return false;
      final username = profile['username'] as String?;
      return _isProfileUsernameValid(username);
    } catch (_) {
      return false;
    }
  }

  /// Whether the signed-in user finished registration (valid username).
  static Future<bool> isCurrentUserProfileComplete() =>
      _isProfileCompleteForCurrentUser();

  static Route<dynamic> generateRoute(RouteSettings settings) {
    try {
      final originalName = settings.name ?? '';
      if (kDebugMode) {
        debugPrint(
          '=== ROUTE SERVICE: Generating route for: $originalName ===',
        );
      }

      final sanitizedName = originalName.contains('?')
          ? originalName.split('?').first
          : originalName;

      if (_isPaymentDeeplinkShimPath(sanitizedName, originalName)) {
        return _paymentDeeplinkShimRoute();
      }

      if (sanitizedName == '/topup' || sanitizedName == '/wallet/topup') {
        return PageRouteBuilder<void>(
          settings: const RouteSettings(name: '/topup-deeplink-shim'),
          opaque: false,
          barrierColor: Colors.transparent,
          maintainState: false,
          pageBuilder: (ctx, _, __) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final navigator = Navigator.of(ctx);
              if (navigator.canPop()) {
                navigator.pop();
              }
            });
            return const SizedBox.shrink();
          },
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        );
      }

      return _buildRoute(
        RouteSettings(name: sanitizedName, arguments: settings.arguments),
      );
    } catch (e, stack) {
      if (kDebugMode) {
        debugPrint('=== ROUTE SERVICE: generateRoute failed: $e ===');
        debugPrint('$stack');
      }
      return _notFoundRoute(
        title: 'خطا در باز کردن صفحه',
        message: 'این مسیر قابل نمایش نیست. لطفاً برگردید.',
      );
    }
  }

  static Route<dynamic> _notFoundRoute({
    String title = 'صفحه پیدا نشد',
    String message = 'این مسیر در دسترس نیست. به صفحه قبل برگردید.',
  }) {
    return MaterialPageRoute(
      builder: (_) => RouteNotFoundScreen(title: title, message: message),
    );
  }

  static T? _argAs<T>(Object? arguments) => arguments is T ? arguments : null;

  static Map<String, dynamic>? _argMap(Object? arguments) {
    if (arguments is Map<String, dynamic>) return arguments;
    if (arguments is Map) {
      return Map<String, dynamic>.from(arguments);
    }
    return null;
  }

  static bool _isPaymentDeeplinkShimPath(String path, String rawName) {
    if (path == '/trainer' || path == '/payment/trainer') return true;
    if (path == '/coach-plan' ||
        path == '/coach_plan' ||
        path == '/payment/coach-plan' ||
        path == '/payment/coach_plan') {
      return true;
    }
    if (path.startsWith('/payment/') && rawName.contains('status=')) {
      return true;
    }
    // gymaipro://payment/coach-plan?... sometimes arrives as /coach-plan?...
    if ((path.contains('coach-plan') || path.contains('coach_plan')) &&
        rawName.contains('status=')) {
      return true;
    }
    return false;
  }

  static Route<dynamic> _paymentDeeplinkShimRoute() {
    return PageRouteBuilder<void>(
      settings: const RouteSettings(name: '/payment-deeplink-shim'),
      opaque: false,
      barrierColor: Colors.transparent,
      maintainState: false,
      pageBuilder: (ctx, _, __) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final navigator = Navigator.of(ctx);
          if (navigator.canPop()) {
            navigator.pop();
          }
        });
        return const SizedBox.shrink();
      },
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }

  static Route<dynamic> _buildSmoothAuthRoute(
    RouteSettings settings,
    Widget child,
  ) {
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 180),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (_, _, _) => child,
      transitionsBuilder: (context, animation, _, page) {
        if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
          return page;
        }
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: const Cubic(0.22, 1, 0.36, 1),
          ),
          child: page,
        );
      },
    );
  }

  static Route<dynamic> _buildRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/':
      case '/main':
        return MaterialPageRoute(
          settings: const RouteSettings(name: '/main'),
          builder: (_) => const MainNavigationScreen(),
        );
      case '/auth':
      case '/login':
      case '/register':
        return _buildSmoothAuthRoute(
          settings,
          _buildProtectedRoute(
            const SmartAuthScreen(),
            settings.name ?? '/auth',
          ),
        );
      case '/dashboard':
        return MaterialPageRoute(builder: (_) => const DashboardScreen());
      case '/admin-dashboard':
        return _roleGuardedRoute(
          settings,
          allow: AppRole.isAdmin,
          builder: (_) => const AdminDashboardScreen(),
        );
      case '/admin-payout-requests':
        return _roleGuardedRoute(
          settings,
          allow: AppRole.isAdmin,
          builder: (_) => const AdminDashboardScreen(
            initialIndex: AdminDashboardScreen.payoutRequestsIndex,
          ),
        );
      case CoachHomeRoute.routeName:
        return CoachHomeRoute.build(settings);
      case CoachChatRoute.routeName:
        return CoachChatRoute.build(settings);
      case LiveWorkoutRoute.routeName:
        return LiveWorkoutRoute.build(settings);
      case WorkoutTodayRoute.routeName:
        return WorkoutTodayRoute.build(settings);
      case ProgramModifyRoute.routeName:
        return ProgramModifyRoute.build(settings);
      case RecoveryRoute.routeName:
        return RecoveryRoute.build(settings);
      case FormGuidanceRoute.routeName:
        return FormGuidanceRoute.build(settings);
      case '/profile':
        return MaterialPageRoute(builder: (_) => const ProfileScreen());
      case '/welcome':
        // بررسی arguments برای jumpToLastPage
        final args = settings.arguments;
        final jumpToLastPage =
            args is Map<String, dynamic> &&
            (args['jumpToLastPage'] as bool? ?? false);
        return _buildSmoothAuthRoute(
          settings,
          _buildProtectedRoute(
            WelcomeScreen(jumpToLastPage: jumpToLastPage),
            '/welcome',
          ),
        );
      case '/offline':
        return MaterialPageRoute(builder: (_) => const OfflineScreen());
      case '/workout-program-builder':
        String? programId;
        String? targetUserId;
        String? targetUserName;
        String? subscriptionIdWp;
        String? paymentTransactionIdWp;
        final args = settings.arguments;
        if (args is String?) {
          programId = args;
        } else if (args is Map<String, dynamic>) {
          programId = args['programId'] as String?;
          targetUserId = args['targetUserId'] as String?;
          targetUserName = args['targetUserName'] as String?;
          subscriptionIdWp = args['subscriptionId'] as String?;
          paymentTransactionIdWp = args['paymentTransactionId'] as String?;
        }
        return MaterialPageRoute(
          builder: (_) => WorkoutProgramBuilderScreen(
            programId: programId,
            targetUserId: targetUserId,
            targetUserName: targetUserName,
            subscriptionId: subscriptionIdWp,
            paymentTransactionId: paymentTransactionIdWp,
          ),
        );
      case '/workout-log':
        final wlArgs = _argMap(settings.arguments);
        final freeMode = wlArgs?['freeMode'] == true;
        return MaterialPageRoute(
          builder: (_) => WorkoutLogScreen(initialFreeMode: freeMode),
        );
      case '/meal-plan-builder':
        String? planId;
        String? targetUserIdMp;
        String? targetUserNameMp;
        String? subscriptionIdMp;
        String? paymentTransactionIdMp;
        final mpArgs = settings.arguments;
        if (mpArgs is String?) {
          planId = mpArgs;
        } else if (mpArgs is Map<String, dynamic>) {
          planId = mpArgs['planId'] as String?;
          targetUserIdMp = mpArgs['targetUserId'] as String?;
          targetUserNameMp = mpArgs['targetUserName'] as String?;
          subscriptionIdMp = mpArgs['subscriptionId'] as String?;
          paymentTransactionIdMp = mpArgs['paymentTransactionId'] as String?;
        }
        return MaterialPageRoute(
          builder: (_) => MealPlanBuilderScreen(
            planId: planId,
            targetUserId: targetUserIdMp,
            targetUserName: targetUserNameMp,
            subscriptionId: subscriptionIdMp,
            paymentTransactionId: paymentTransactionIdMp,
          ),
        );
      case '/meal-log':
        final mealPlanId =
            _argAs<String>(settings.arguments) ??
            _argMap(settings.arguments)?['mealPlanId'] as String?;
        return MaterialPageRoute(
          builder: (_) => FoodLogScreen(mealPlanId: mealPlanId),
        );

      case '/trainer-profile':
      case '/user-profile':
        final userId = _argAs<String>(settings.arguments)?.trim();
        if (userId == null || userId.isEmpty) {
          return _notFoundRoute(
            title: 'پروفایل پیدا نشد',
            message: 'شناسه کاربر برای این صفحه ارسال نشده است.',
          );
        }
        return MaterialPageRoute(
          builder: (_) => UserProfileScreen(userId: userId),
        );
      case '/store':
        return MaterialPageRoute(builder: (_) => const StoreScreen());
      case '/exercise-list':
        return MaterialPageRoute(builder: (_) => const ExerciseListScreen());
      case '/exercise-detail':
        final exerciseArgs = _argMap(settings.arguments);
        final exercise = exerciseArgs?['exercise'];
        if (exercise is! Exercise) {
          return _notFoundRoute(
            title: 'تمرین پیدا نشد',
            message: 'اطلاعات این حرکت در دسترس نیست.',
          );
        }
        return MaterialPageRoute(
          builder: (_) => ExerciseDetailScreen(exercise: exercise),
        );
      case '/ai-programs':
        return MaterialPageRoute(builder: (_) => const AIProgramsScreen());
      case '/program-type-selection':
        return MaterialPageRoute(
          builder: (_) => const ProgramTypeSelectionScreen(),
        );
      case '/my-programs':
        return MaterialPageRoute(
          builder: (_) => const MyClubMainScreen(
            initialTabIndex: MyClubTabs.programs,
          ),
        );
      case '/my-club':
        final args = _argMap(settings.arguments);
        return MaterialPageRoute(
          builder: (_) => const MyClubMainScreen(),
          settings: RouteSettings(arguments: args),
        );
      case '/food-list':
        return MaterialPageRoute(builder: (_) => const FoodListScreen());
      case '/favorite-foods':
        return MaterialPageRoute(builder: (_) => const FavoriteFoodsScreen());
      case '/music-favorites':
        return MaterialPageRoute(builder: (_) => const MusicFavoritesScreen());
      case '/food-detail':
        final food = _argAs<Food>(settings.arguments);
        if (food == null) {
          return _notFoundRoute(
            title: 'غذا پیدا نشد',
            message: 'اطلاعات این غذا در دسترس نیست.',
          );
        }
        return MaterialPageRoute(builder: (_) => FoodDetailScreen(food: food));
      case '/academy':
      case '/articles':
        final academyTab = settings.name == '/articles'
            ? 0
            : (_argAs<int>(settings.arguments) ?? 0);
        return MaterialPageRoute(
          builder: (_) => AcademyMainScreen(initialTabIndex: academyTab),
        );
      case '/trainer-ranking':
        return MaterialPageRoute(builder: (_) => const TrainerRankingScreen());
      case '/leaderboard':
      case '/ranking':
        return MaterialPageRoute(builder: (_) => const LeaderboardScreen());
      case '/achievements':
        return MaterialPageRoute(builder: (_) => const AchievementsScreen());
      case '/trainer-detail':
        final args = _argMap(settings.arguments);
        final trainerId = args?['trainerId'] as String?;
        if (trainerId == null) {
          // اگر trainerId نبود، به صفحه لیست مربیان برگرد
          return MaterialPageRoute(
            builder: (_) => const TrainerRankingScreen(),
          );
        }
        // لود کردن trainer و نمایش صفحه
        return MaterialPageRoute(
          builder: (_) => _TrainerDetailRouteBuilder(trainerId: trainerId),
        );
      case '/article-detail':
        final article = _argAs<Article>(settings.arguments);
        if (article == null) {
          return _notFoundRoute(
            title: 'مقاله پیدا نشد',
            message: 'این مقاله دیگر در دسترس نیست.',
          );
        }
        return MaterialPageRoute(
          builder: (_) => ArticleDetailScreen(article: article),
        );
      case '/conversations':
        return _integratedSocialTabRoute(settings: settings, initialTab: 0);
      case '/chat-main':
        final initialTabIndex =
            _argAs<int>(settings.arguments) ??
            _argMap(settings.arguments)?['initialTabIndex'] as int? ??
            0;
        return _integratedSocialTabRoute(
          settings: settings,
          initialTab: initialTabIndex.clamp(0, 1),
        );

      case '/chat':
        final chatArgs = _argMap(settings.arguments);
        final otherUserId = (chatArgs?['otherUserId'] as String?)?.trim() ?? '';
        final otherUserName =
            (chatArgs?['otherUserName'] as String?)?.trim() ?? 'کاربر';
        if (otherUserId.isEmpty) {
          return _notFoundRoute(
            title: 'گفتگو پیدا نشد',
            message: 'شناسه کاربر برای باز کردن چت موجود نیست.',
          );
        }
        return MaterialPageRoute(
          builder: (_) => ChatScreen(
            otherUserId: otherUserId,
            otherUserName: otherUserName,
          ),
        );
      case '/client-management':
        return _roleGuardedRoute(
          settings,
          allow: (r) => AppRole.isTrainer(r) || AppRole.isAdmin(r),
          builder: (_) => const ClientManagementScreen(),
        );
      case '/trainer-dashboard':
        final args = settings.arguments;
        final int? initialTabIndex = args is int
            ? args
            : (args is Map<String, dynamic>
                ? (args['initialTabIndex'] as int?) ??
                    (args['initialTab'] as int?)
                : null);
        return _roleGuardedRoute(
          settings,
          allow: (r) => AppRole.isTrainer(r) || AppRole.isAdmin(r),
          builder: (_) => TrainerDashboardScreen(
            initialTabIndex: initialTabIndex?.clamp(0, TrainerDeskTabs.last),
          ),
        );
      case '/trainer-channel':
        return _roleGuardedRoute(
          settings,
          allow: (r) => AppRole.isTrainer(r) || AppRole.isAdmin(r),
          builder: (_) => const TrainerChannelManageScreen(),
        );
      case '/trainer-channel-preview':
        final args = _argMap(settings.arguments);
        final trainer = args?['trainer'] as UserProfile?;
        if (trainer == null) {
          return MaterialPageRoute(
            builder: (_) => const TrainerChannelManageScreen(),
          );
        }
        return MaterialPageRoute(
          builder: (_) => TrainerChannelScreen(trainer: trainer),
        );
      case '/notifications':
        return MaterialPageRoute(builder: (_) => const NotificationsScreen());
      case '/notification-settings':
        return MaterialPageRoute(
          builder: (_) => const NotificationSettingsScreen(),
        );
      case '/private-message-notification-settings':
        return MaterialPageRoute(
          builder: (_) => const PrivateMessageNotificationSettingsScreen(),
        );
      case '/settings':
        return MaterialPageRoute(builder: (_) => const SettingsScreen());
      case '/referral':
      case '/invite-friends':
        return MaterialPageRoute(builder: (_) => const ReferralGuideScreen());
      case LegalRoutes.privacy:
      case LegalRoutes.terms:
      case LegalRoutes.about:
      case LegalRoutes.licenses:
        return LegalRoutes.build(settings);

      // Payment routes
      case '/payment':
        final plan = _argAs<PaymentPlan>(settings.arguments);
        if (plan == null) {
          return _notFoundRoute(
            title: 'پرداخت در دسترس نیست',
            message: 'اطلاعات پلن پرداخت ناقص است. دوباره از لیست پلن‌ها وارد شوید.',
          );
        }
        return MaterialPageRoute(builder: (_) => PaymentScreen(plan: plan));
      case '/wallet':
        return MaterialPageRoute(builder: (_) => const WalletScreen());
      case '/wallet-charge':
        return MaterialPageRoute(builder: (_) => const WalletChargeScreen());
      case '/subscriptions':
        return MaterialPageRoute(builder: (_) => const SubscriptionScreen());
      case '/payment-history':
        return MaterialPageRoute(builder: (_) => const PaymentHistoryScreen());

      default:
        return _notFoundRoute();
    }
  }

  static Future<String> getInitialRoute() async {
    try {
      debugPrint('=== ROUTE SERVICE: Starting getInitialRoute ===');
      final authService = AuthStateService();

      // Hydrate + refresh if needed. Null means no usable session.
      await authService.restoreSession();
      final isLoggedIn = await authService.isLoggedIn();
      debugPrint('=== ROUTE SERVICE: Login state: $isLoggedIn ===');

      if (isLoggedIn) {
        final currentUser = GymBackend.instance.client.auth.currentUser;
        debugPrint(
          '=== ROUTE SERVICE: Current user: ${currentUser?.id ?? "null"} ===',
        );

        if (currentUser != null) {
          try {
            final profile = await SimpleProfileService.getCurrentProfile();
            if (profile == null) {
              final backendOk =
                  await BackendReachabilityService.isBackendReachable(
                    timeout: const Duration(seconds: 4),
                  );
              if (!backendOk) {
                debugPrint(
                  '=== ROUTE SERVICE: Profile fetch failed, backend down → /offline ===',
                );
                return '/offline';
              }
              debugPrint(
                '=== ROUTE SERVICE: Profile incomplete/missing. Keeping session and returning /register ===',
              );
              return '/register';
            }
            final username = profile['username'] as String?;
            if (_isProfileUsernameValid(username)) {
              debugPrint(
                '=== ROUTE SERVICE: Profile complete. Returning /main ===',
              );
              return '/main';
            }
            debugPrint(
              '=== ROUTE SERVICE: Profile incomplete/missing. Keeping session and returning /register ===',
            );
            return '/register';
          } catch (e) {
            debugPrint(
              '=== ROUTE SERVICE: Profile check error ($e) → /offline ===',
            );
            return '/offline';
          }
        }

        debugPrint(
          '=== ROUTE SERVICE: Session exists but currentUser is null. Returning /welcome ===',
        );
        return '/welcome';
      }

      final isOnline = await ConnectivityService.instance.checkNow();
      if (!isOnline) {
        debugPrint(
          '=== ROUTE SERVICE: Offline detected, returning /offline ===',
        );
        return '/offline';
      }

      // Expired local session that failed to refresh = backend/DNS problem.
      final stale = GymBackend.instance.client.auth.currentSession;
      if (stale != null && stale.isExpired) {
        debugPrint(
          '=== ROUTE SERVICE: Expired session, refresh failed. Returning /offline ===',
        );
        return '/offline';
      }

      // Prefer the cheaper cached backend probe; fall back to a short HTTP check.
      var backendReachable = await ConnectivityService.instance
          .canReachAppBackend();
      if (!backendReachable) {
        backendReachable = await BackendReachabilityService.isBackendReachable(
          timeout: const Duration(seconds: 2),
        );
      }
      if (!backendReachable) {
        debugPrint(
          '=== ROUTE SERVICE: Backend unreachable. Returning /offline ===',
        );
        return '/offline';
      }

      debugPrint(
        '=== ROUTE SERVICE: User not logged in, returning /welcome ===',
      );
      return '/welcome';
    } catch (e) {
      debugPrint('=== ROUTE SERVICE: Error in getInitialRoute: $e ===');
      try {
        if (await AuthStateService().isLoggedIn()) {
          return '/main';
        }
      } catch (_) {}
      return '/offline';
    }
  }

  /// Build protected route that redirects logged in users
  /// Uses a StatefulWidget to cache the auth check result and prevent rebuilds
  static Widget _buildProtectedRoute(Widget child, String routeName) {
    return _ProtectedRouteWrapper(routeName: routeName, child: child);
  }

  /// Check if user is logged in
  static Future<bool> _checkIfUserIsLoggedIn() async {
    try {
      final authService = AuthStateService();
      return await authService.isLoggedIn();
    } catch (e) {
      debugPrint('=== ROUTE SERVICE: Error checking login status: $e ===');
      return false;
    }
  }

  /// تب اجتماعی داخل shell است — route جدا push نشود تا منوی پایین بماند.
  static MaterialPageRoute<void> _integratedSocialTabRoute({
    required RouteSettings settings,
    required int initialTab,
  }) {
    final tab = initialTab.clamp(0, 1);
    return MaterialPageRoute(
      settings: settings,
      builder: (context) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          if (MainNavigationScreen.isShellActive) {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
            openMainSocial(initialTab: tab);
            return;
          }
        });

        if (MainNavigationScreen.isShellActive) {
          return const SizedBox.shrink();
        }
        return ChatMainScreen(initialTabIndex: tab);
      },
    );
  }
}

/// Wrapper widget that caches the auth check result to prevent rebuild loops
class _ProtectedRouteWrapper extends StatefulWidget {
  const _ProtectedRouteWrapper({required this.child, required this.routeName});

  final Widget child;
  final String routeName;

  @override
  State<_ProtectedRouteWrapper> createState() => _ProtectedRouteWrapperState();
}

class _ProtectedRouteWrapperState extends State<_ProtectedRouteWrapper> {
  Future<bool>? _authCheckFuture;
  bool? _cachedAuthResult;
  Future<bool>? _profileCompleteFuture;
  bool? _cachedProfileComplete;
  bool _hasRedirected = false;

  @override
  void initState() {
    super.initState();
    // Cache the future on first build only
    _authCheckFuture = RouteService._checkIfUserIsLoggedIn();
    _authCheckFuture!.then((result) {
      if (!mounted) return;
      setState(() {
        _cachedAuthResult = result;
      });
      // Anonymous welcome/login/register must not hit the network for profile.
      if (!result) {
        _cachedProfileComplete = false;
        return;
      }
      _profileCompleteFuture = RouteService._isProfileCompleteForCurrentUser();
      _profileCompleteFuture!.then((complete) {
        if (!mounted) return;
        setState(() {
          _cachedProfileComplete = complete;
        });
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // If we have a cached result, use it immediately
    if (_cachedAuthResult != null) {
      final isLoggedIn = _cachedAuthResult!;

      // If user is logged in and on a restricted route, only redirect if profile is complete.
      // If profile is incomplete, allow user to stay on /register to finish setup.
      if (isLoggedIn &&
          !NavigationGuard.isRouteAllowedForLoggedInUser(widget.routeName) &&
          !_hasRedirected) {
        if (_cachedProfileComplete == null) {
          return FutureBuilder<bool>(
            future: _profileCompleteFuture,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              final complete = snap.data ?? false;
              // cache
              _cachedProfileComplete = complete;
              if (complete) {
                _hasRedirected = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      NavigationGuard.getRedirectRouteForLoggedInUser(),
                      (route) => false,
                    );
                  }
                });
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              return widget.child;
            },
          );
        } else {
          final complete = _cachedProfileComplete!;
          if (complete) {
            _hasRedirected = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  NavigationGuard.getRedirectRouteForLoggedInUser(),
                  (route) => false,
                );
              }
            });
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
        }
      }

      return widget.child;
    }

    // While waiting for auth check, keep obsidian background without white/spinner flash.
    return FutureBuilder<bool>(
      future: _authCheckFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFF08090B),
            body: SizedBox.shrink(),
          );
        }

        final isLoggedIn = snapshot.data ?? false;

        if (isLoggedIn &&
            !NavigationGuard.isRouteAllowedForLoggedInUser(widget.routeName) &&
            !_hasRedirected) {
          return FutureBuilder<bool>(
            future: _profileCompleteFuture,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              final complete = snap.data ?? false;
              _cachedProfileComplete = complete;
              if (complete && !_hasRedirected) {
                _hasRedirected = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    try {
                      Navigator.pushNamedAndRemoveUntil(
                        context,
                        NavigationGuard.getRedirectRouteForLoggedInUser(),
                        (route) => false,
                      );
                    } catch (e) {
                      debugPrint('Error in route redirect: $e');
                    }
                  }
                });
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              return widget.child;
            },
          );
        }

        return widget.child;
      },
    );
  }
}

/// Widget builder برای صفحه trainer detail که trainer را از ID لود می‌کند
class _TrainerDetailRouteBuilder extends StatefulWidget {
  const _TrainerDetailRouteBuilder({required this.trainerId});
  final String trainerId;

  @override
  State<_TrainerDetailRouteBuilder> createState() =>
      _TrainerDetailRouteBuilderState();
}

class _TrainerDetailRouteBuilderState
    extends State<_TrainerDetailRouteBuilder> {
  final TrainerRankingService _service = TrainerRankingService();
  bool _isLoading = true;
  UserProfile? _trainer;

  @override
  void initState() {
    super.initState();
    _loadTrainer();
  }

  Future<void> _loadTrainer() async {
    try {
      final trainer = await _service.getTrainerDetails(widget.trainerId);
      if (mounted) {
        setState(() {
          _trainer = trainer;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading trainer: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_trainer == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('مربی یافت نشد')),
        body: const Center(child: Text('مربی یافت نشد')),
      );
    }

    return TrainerDetailScreen(trainer: _trainer!);
  }
}

MaterialPageRoute<dynamic> _roleGuardedRoute(
  RouteSettings settings, {
  required bool Function(String?) allow,
  required WidgetBuilder builder,
}) {
  return MaterialPageRoute<dynamic>(
    settings: settings,
    builder: (ctx) => _RoleGuardGate(allow: allow, builder: builder),
  );
}

class _RoleGuardGate extends StatefulWidget {
  const _RoleGuardGate({required this.allow, required this.builder});
  final bool Function(String?) allow;
  final WidgetBuilder builder;

  @override
  State<_RoleGuardGate> createState() => _RoleGuardGateState();
}

class _RoleGuardGateState extends State<_RoleGuardGate> {
  late final Future<Map<String, dynamic>?> _profileFuture =
      SimpleProfileService.getCurrentProfile();
  bool _redirected = false;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final role = snapshot.data?['role'] as String?;
        if (widget.allow(role)) {
          return widget.builder(context);
        }
        if (!_redirected) {
          _redirected = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'شما دسترسی لازم برای مشاهده این بخش را ندارید',
                  textDirection: TextDirection.rtl,
                ),
              ),
            );
            Navigator.of(context).pushNamedAndRemoveUntil(
              '/main',
              (route) => false,
            );
          });
        }
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}
