import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:gymaipro/ai/config/ai_engine_config.dart';
import 'package:gymaipro/ai/services/user_context_cache_service.dart';
import 'package:gymaipro/auth/services/auth_service.dart';
import 'package:gymaipro/auth/services/auth_state_service.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/crash_report_service.dart';
import 'package:gymaipro/core/socket_service.dart';
import 'package:gymaipro/core/splash/boot_state.dart';
import 'package:gymaipro/notification/notification_service.dart';
import 'package:gymaipro/notification/services/private_message_notification_service.dart';
import 'package:gymaipro/services/ai_exercise_read_service.dart';
import 'package:gymaipro/services/backend_reachability_service.dart';
import 'package:gymaipro/services/connectivity_service.dart';
import 'package:gymaipro/services/exercise_service.dart';
import 'package:gymaipro/services/food_service.dart';
import 'package:gymaipro/services/route_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/services/video_cache_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Handles all application initialization logic
class AppInitializer {
  /// Guards one-time core SDKs (Firebase, Backend, timezone).
  static bool _coreInitialized = false;

  /// Whether Backend.initialize() completed successfully.
  static bool _backendInitialized = false;
  static bool _backgroundServicesStarted = false;
  static bool _networkHeavyServicesStarted = false;

  /// Check if backend is ready before accessing remote services.
  static bool get isBackendReady => _backendInitialized;
  static bool get isGymBackendReady => _backendInitialized;

  /// Maximum time the entire initialization is allowed to take.
  static const Duration _globalTimeout = Duration(seconds: 25);

  /// Initialize all app services and dependencies.
  static Future<AppInitResult> initialize({
    void Function(BootStage stage)? onStageChanged,
  }) async {
    try {
      return await _doInitialize(onStageChanged: onStageChanged).timeout(
        _globalTimeout,
        onTimeout: () {
          if (kDebugMode) {
            debugPrint(
              '⚠️ App initialization timed out after ${_globalTimeout.inSeconds}s — proceeding with best-effort result',
            );
          }
          return _buildBestEffortResult();
        },
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('Error during app initialization: $e');
        debugPrint('Stack trace: $stackTrace');
      }
      return AppInitResult(
        success: false,
        initialRoute: '/welcome',
        authService: AuthService(),
      );
    }
  }

  /// Build the best possible result when init times out or partially fails.
  static Future<AppInitResult> _buildBestEffortResult() async {
    if (!_backendInitialized) {
      final fallbackRoute = await _determineFallbackRouteWithoutBackend();
      return AppInitResult(
        success: true,
        initialRoute: fallbackRoute,
        authService: AuthService(),
      );
    }

    try {
      final authStateService = AuthStateService();
      final restored = await authStateService
          .restoreSession()
          .timeout(const Duration(seconds: 10), onTimeout: () => null);
      if (restored != null && !restored.isExpired) {
        if (kDebugMode) {
          debugPrint('Bootstrap best-effort: valid session → /main');
        }
        return AppInitResult(
          success: true,
          initialRoute: '/main',
          authService: AuthService(),
        );
      }
    } catch (_) {}

    if (kDebugMode) {
      debugPrint('Bootstrap best-effort: no usable session → /offline');
    }
    return AppInitResult(
      success: true,
      initialRoute: '/offline',
      authService: AuthService(),
    );
  }

  static Future<AppInitResult> _doInitialize({
    void Function(BootStage stage)? onStageChanged,
  }) async {
    onStageChanged?.call(BootStage.initializingServices);
    if (!_coreInitialized) {
      await _loadEnvironmentVariables();
      _configureSystemUI();
      _initializeTimezone();
      await Future.wait([
        _initializeFirebase(),
        _initializeBackend(),
      ]);
      _coreInitialized = true;
    } else {
      if (!dotenv.isInitialized) {
        await _loadEnvironmentVariables();
      }
      if (!_backendInitialized) {
        await _initializeBackend();
      }
    }

    onStageChanged?.call(BootStage.restoringSession);
    if (_backendInitialized) {
      await _setupAuth();
    }

    unawaited(_initializeAppServices());

    final initialRoute = _backendInitialized
        ? await _determineInitialRoute()
        : await _determineFallbackRouteWithoutBackend();

    return AppInitResult(
      success: true,
      initialRoute: initialRoute,
      authService: AuthService(),
    );
  }

  static Future<void> _loadEnvironmentVariables() async {
    if (kReleaseMode || kIsWeb) return;
    if (dotenv.isInitialized) return;

    if (AppConfig.apiBaseUrl.isNotEmpty) {
      debugPrint('✅ Config loaded (--dart-define-from-file)');
      final engine = AiEngineConfig.mode.name;
      final route = AiEngineConfig.usesServerProxyRoute
          ? 'server-proxy'
          : (AppConfig.openaiApiKey.isNotEmpty ? 'direct' : 'none');
      debugPrint('✅ AI engine: $engine (route=$route)');
      return;
    }

    try {
      await dotenv.load();
      debugPrint('✅ Environment variables loaded from .env asset');
    } catch (e) {
      debugPrint('❌ Config not loaded: $e');
    }
  }

  static void _configureSystemUI() {
    SystemChrome.setSystemUIOverlayStyle(
      AppTheme.systemOverlayStyleFor(Brightness.light),
    );
  }

  static Future<void> _initializeFirebase() async {
    try {
      if (kIsWeb || !AppConfig.firebasePushEnabled) {
        if (kDebugMode) {
          debugPrint('Skipping Firebase initialization (web or push disabled)');
        }
      } else {
        await Firebase.initializeApp();
        if (kDebugMode) {
          debugPrint('Firebase initialized successfully');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Firebase initialization failed (expected if offline): $e');
      }
    }
  }

  static void _initializeTimezone() {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Tehran'));
    if (kDebugMode) {
      debugPrint('Timezone initialized for Tehran');
    }
  }

  static Future<void> _initializeBackend() async {
    ApiClient.instance.init();
    await ApiClient.instance.ensureTokenLoaded();
    _backendInitialized = true;

    try {
      unawaited(SocketService.instance.connect());
    } catch (_) {}

    if (kDebugMode) {
      debugPrint('NestJS API Client & WebSockets initialized successfully');
    }
    unawaited(CrashReportService.instance.flush());
  }

  static Future<void> _initializeAppServices() async {
    final canBackend = await ConnectivityService.instance.canReachAppBackend();

    if (!_backgroundServicesStarted) {
      _backgroundServicesStarted = true;

      if (!kIsWeb) {
        unawaited(_initVideoCacheService());
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 1800), () async {
            await _initNotificationService();
          }),
        );
      }
    }

    if (canBackend && !_networkHeavyServicesStarted) {
      _networkHeavyServicesStarted = true;
      final prefs = await SharedPreferences.getInstance();
      final loggedIn = prefs.getString('access_token')?.isNotEmpty == true;
      final exerciseDelay = Duration(milliseconds: loggedIn ? 1400 : 18000);
      final foodDelay = Duration(milliseconds: loggedIn ? 2000 : 20000);
      unawaited(
        Future<void>.delayed(exerciseDelay, () async {
          await _initExerciseService();
        }),
      );
      unawaited(
        Future<void>.delayed(foodDelay, () async {
          await _initFoodService();
        }),
      );
      if (loggedIn) {
        unawaited(
          Future<void>.delayed(const Duration(seconds: 18), () async {
            await _preloadAIExercises();
          }),
        );
      }
    } else if (!canBackend && kDebugMode) {
      debugPrint(
        'Skipping startup network-heavy services due to offline DNS state',
      );
    }
  }

  static Future<void> _preloadAIExercises() async {
    try {
      final canBackend = await ConnectivityService.instance.canReachAppBackend();
      if (!canBackend) return;

      final exercises = await AIExerciseReadService().getExercisesForAI();
      if (kDebugMode) {
        debugPrint('AI exercises preloaded: ${exercises.length} exercises');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error preloading AI exercises: $e');
      }
    }
  }

  static Future<void> _initExerciseService() async {
    try {
      await ExerciseService.initAll();
      if (kDebugMode) {
        debugPrint('Exercise service initialized');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error initializing exercise service: $e');
      }
    }
  }

  static Future<void> _initFoodService() async {
    try {
      await FoodService.initAll();
      if (kDebugMode) {
        debugPrint('Food service initialized');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error initializing food service: $e');
      }
    }
  }

  static Future<void> _initVideoCacheService() async {
    try {
      await VideoCacheService().initialize();
      if (kDebugMode) {
        debugPrint('Video cache service initialized');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error initializing video cache service: $e');
      }
    }
  }


  static Future<void> _initNotificationService() async {
    try {
      final notificationService = NotificationService();
      await notificationService.initialize().timeout(
        const Duration(seconds: 4),
        onTimeout: () {
          if (kDebugMode) {
            debugPrint('NotificationService init timed out; continuing startup');
          }
        },
      );
      if (kDebugMode) {
        debugPrint('Notification service initialized');
      }

      final privateMessageNotificationService =
          PrivateMessageNotificationService();
      await privateMessageNotificationService.initialize().timeout(
        const Duration(seconds: 4),
        onTimeout: () {
          if (kDebugMode) {
            debugPrint(
              'PrivateMessageNotificationService init timed out; continuing startup',
            );
          }
        },
      );
      if (kDebugMode) {
        debugPrint('Private message notification service initialized');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error initializing notification service: $e');
      }
    }
  }

  static Future<void> _setupAuth() async {
    if (!_backendInitialized) return;

    try {
      final authStateService = AuthStateService();
      final canUseBackend = await ConnectivityService.instance.canReachAppBackend();

      if (kDebugMode) {
        debugPrint('Setting up auth - Backend reachable: $canUseBackend');
      }

      await Future<void>.delayed(const Duration(milliseconds: 100));
      final session = await authStateService.restoreSession();

      if (session != null) {
        if (kDebugMode) {
          debugPrint(
            'Session restored successfully for user: ${session.user.id}',
          );
        }

        if (canUseBackend) {
          unawaited(_verifyAndRefreshProfileInBackground(session));
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error setting up auth: $e');
      }
    }
  }

  static Future<void> _verifyAndRefreshProfileInBackground(
    Session session,
  ) async {
    try {
      final profile = await SimpleProfileService.getCurrentProfile();
      if (profile != null) {
        unawaited(UserContextCacheService.refreshUserContextCache());
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error in background profile verification: $e');
      }
    }
  }

  static Future<String> _determineInitialRoute() async {
    try {
      return await RouteService.getInitialRoute();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error determining initial route: $e');
      }
      return '/welcome';
    }
  }

  static Future<String> _determineFallbackRouteWithoutBackend() async {
    try {
      if (kIsWeb) return '/welcome';
      final isOnline = await ConnectivityService.instance.checkNow();
      if (!isOnline) return '/offline';
      final backendReachable = await BackendReachabilityService
          .isBackendReachable();
      return backendReachable ? '/welcome' : '/offline';
    } catch (_) {
      return '/welcome';
    }
  }
}

/// Result of app initialization
class AppInitResult {
  const AppInitResult({
    required this.success,
    required this.initialRoute,
    required this.authService,
  });

  final bool success;
  final String initialRoute;
  final AuthService authService;
}
