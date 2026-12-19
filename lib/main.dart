import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/achievements/services/achievement_service.dart';
import 'package:gymaipro/chat/services/chat_unread_notifier.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/core/app_error_handler.dart';
import 'package:gymaipro/core/app_initializer.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/core/lifecycle_observer.dart';
import 'package:gymaipro/core/performance_monitor.dart';
import 'package:gymaipro/core/splash/boot_state.dart';
import 'package:gymaipro/core/splash/gym_splash_screen.dart';
import 'package:gymaipro/core/web_interaction.dart';
import 'package:gymaipro/debug/global_key_debugger.dart';
import 'package:gymaipro/payment/services/payment_deeplink_service.dart';
import 'package:gymaipro/services/connectivity_service.dart';
import 'package:gymaipro/services/backend_reachability_service.dart';
import 'package:gymaipro/services/notification_navigation_service.dart';
import 'package:gymaipro/notification/providers/notification_provider.dart';
import 'package:gymaipro/services/route_service.dart';
import 'package:gymaipro/academy/services/music_player_service.dart';
import 'package:gymaipro/services/score_service.dart';
import 'package:gymaipro/auth/services/auth_service.dart';
import 'package:gymaipro/services/video_download_manager.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/theme/theme_provider.dart';
import 'package:gymaipro/utils/image_picker_config.dart';
import 'package:gymaipro/widgets/app_update_coordinator.dart';
import 'package:gymaipro/widgets/ios_pwa_install_banner.dart';
import 'package:gymaipro/widgets/offline_banner.dart';
import 'package:gymaipro/widgets/vpn_warning_banner.dart';
import 'package:provider/provider.dart';
import 'package:responsive_framework/responsive_framework.dart';

void main() {
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    if (kIsWeb) {
      usePathUrlStrategy();
    }
    configureImagePickerForPlatform();
    AppErrorHandler.initialize();
    runApp(const BootstrapApp());
  }, AppErrorHandler.handleUncaughtError);
}

// ─────────────────────────────────────────────────────────────────────────────
// Bootstrap — Handles initialization with timeout, auto-retry & connectivity
// ─────────────────────────────────────────────────────────────────────────────

class BootstrapApp extends StatefulWidget {
  const BootstrapApp({super.key});

  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<BootstrapApp> {
  BootPhase _phase = BootPhase.loading;
  BootStage _stage = BootStage.connecting;
  AppInitResult? _result;

  bool _isInitializing = false;
  bool _isRetrying = false;
  bool _showSlowHint = false;
  bool _exitVeilDismissed = false;
  BootFailureReason _failureReason = BootFailureReason.noNetwork;
  Timer? _slowTimer;
  StreamSubscription<bool>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    unawaited(_startInit());
    _listenConnectivity();
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _connectivitySub?.cancel();
    super.dispose();
  }

  void _updateStage(BootStage nextStage) {
    if (!mounted || _phase != BootPhase.loading || _stage == nextStage) return;
    setState(() => _stage = nextStage);
  }

  Future<void> _startInit() async {
    if (_phase == BootPhase.done) return;
    if (_isInitializing) return;

    _isInitializing = true;
    _slowTimer?.cancel();
    setState(() {
      _phase = BootPhase.loading;
      _stage = BootStage.connecting;
      _showSlowHint = false;
      _isRetrying = false;
    });

    // After 6s show a subtle hint — user is never left wondering
    _slowTimer = Timer(const Duration(seconds: 6), () {
      if (mounted && _phase == BootPhase.loading) {
        setState(() => _showSlowHint = true);
      }
    });

    try {
      final online = await ConnectivityService.instance.checkNow();
      if (!online) {
        _slowTimer?.cancel();
        if (!mounted) return;
        setState(() {
          _phase = BootPhase.failed;
          _failureReason = BootFailureReason.noNetwork;
        });
        return;
      }

      final result = await AppInitializer.initialize(
        onStageChanged: _updateStage,
      );
      _slowTimer?.cancel();
      if (!mounted) return;

      if (result.success) {
        if (kDebugMode &&
            !AppInitializer.isBackendReady &&
            AppConfig.apiBaseUrl.isEmpty) {
          setState(() {
            _phase = BootPhase.failed;
            _failureReason = BootFailureReason.missingConfig;
          });
          return;
        }
        setState(() {
          _phase = BootPhase.done;
          _result = result;
        });
      } else {
        final backendReachable =
            await BackendReachabilityService.isBackendReachable();
        if (!mounted) return;
        setState(() {
          _phase = BootPhase.failed;
          _failureReason = backendReachable
              ? BootFailureReason.initError
              : BootFailureReason.serverUnreachable;
        });
      }
    } catch (e) {
      _slowTimer?.cancel();
      if (kDebugMode) debugPrint('Bootstrap init error: $e');
      if (!mounted) return;
      setState(() {
        _phase = BootPhase.failed;
        _failureReason = BootFailureReason.initError;
      });
    } finally {
      _isInitializing = false;
      if (mounted && _isRetrying) {
        setState(() => _isRetrying = false);
      }
    }
  }

  Future<void> _retryInit() async {
    if (_isRetrying || _isInitializing) return;
    setState(() => _isRetrying = true);

    final online = await ConnectivityService.instance.checkNow();
    if (!online) {
      if (!mounted) return;
      setState(() {
        _phase = BootPhase.failed;
        _failureReason = BootFailureReason.noNetwork;
        _isRetrying = false;
      });
      return;
    }
    await _startInit();
  }

  void _listenConnectivity() {
    ConnectivityService.instance.ensureListening();
    unawaited(ConnectivityService.instance.checkNow());

    _connectivitySub = ConnectivityService.instance.isConnectedStream.listen((
      online,
    ) {
      if (online && _phase != BootPhase.done && !_isInitializing) {
        unawaited(_startInit());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == BootPhase.done && _result != null) {
      final app = LifecycleObserver(
        child: MyApp(
          initialRoute: _result!.initialRoute,
          authService: _result!.authService,
        ),
      );
      if (_exitVeilDismissed) return app;
      return Stack(
        alignment: Alignment.center,
        textDirection: TextDirection.rtl,
        children: [
          app,
          Positioned.fill(
            child: GymSplashExitVeil(
              onCompleted: () {
                if (mounted && !_exitVeilDismissed) {
                  setState(() => _exitVeilDismissed = true);
                }
              },
            ),
          ),
        ],
      );
    }

    return GymSplashMaterialApp(
      phase: _phase,
      stage: _stage,
      showSlowHint: _showSlowHint,
      failureReason: _failureReason,
      isRetrying: _isRetrying,
      onRetry: _retryInit,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MyApp — The real application after successful initialization
// ─────────────────────────────────────────────────────────────────────────────

class MyApp extends StatefulWidget {
  const MyApp({
    required this.initialRoute,
    required this.authService,
    super.key,
  });

  final String initialRoute;
  final AuthService authService;
  static GlobalKey<NavigatorState> get navigatorKey => appNavigatorKey;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final PaymentDeeplinkService _deeplinkService = PaymentDeeplinkService();
  late final ChatUnreadNotifier _chatUnreadNotifier;

  @override
  void initState() {
    super.initState();
    _chatUnreadNotifier = ChatUnreadNotifier();
    PerformanceMonitor.instance.start();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ConnectivityService.instance.initialize();
      _checkGlobalKeyStatus();
      _initializeServices();
      _checkPendingNavigation();
    });
  }

  void _initializeServices() {
    final context = MyApp.navigatorKey.currentContext;
    if (context == null || !mounted) {
      Future<void>.delayed(const Duration(milliseconds: 100), () {
        if (mounted) _initializeServices();
      });
      return;
    }

    _deeplinkService.initialize(context);
    _deeplinkService.handleInitialLink();

    Future<void>.delayed(const Duration(milliseconds: 300), () {
      if (mounted) _chatUnreadNotifier.initialize(widget.authService);
    });

    Future<void>.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        final scoreService = ScoreService();
        scoreService.init().catchError((Object e) {
          debugPrint('Error initializing ScoreService: $e');
        });
        MusicPlayerService().init().catchError((Object error) {
          debugPrint('Error initializing MusicPlayerService: $error');
        });
      }
    });
  }

  void _checkPendingNavigation() {
    Future<void>.delayed(const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      final navContext = MyApp.navigatorKey.currentContext ?? context;
      if (!navContext.mounted) return;

      try {
        await NotificationNavigationService.checkPendingNavigation(navContext);
      } catch (e) {
        debugPrint('Error in pending navigation: $e');
        Future<void>.delayed(const Duration(seconds: 1), () async {
          if (!mounted) return;
          final retryNavContext = MyApp.navigatorKey.currentContext ?? context;
          if (!retryNavContext.mounted) return;
          try {
            await NotificationNavigationService.checkPendingNavigation(
              retryNavContext,
            );
          } catch (retryError) {
            debugPrint('Error in retry pending navigation: $retryError');
          }
        });
      }
    });
  }

  void _checkGlobalKeyStatus() {
    if (!kDebugMode) return;
    if (GlobalKeyDebugger.hasGlobalKeyIssue()) {
      debugPrint('⚠️ GlobalKey issue detected!');
      GlobalKeyDebugger.printStatus();
    }
  }

  @override
  void dispose() {
    PerformanceMonitor.instance.stop();
    _deeplinkService.dispose();
    _chatUnreadNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthService>.value(value: widget.authService),
        ChangeNotifierProvider<ChatUnreadNotifier>.value(
          value: _chatUnreadNotifier,
        ),
        ChangeNotifierProvider<ScoreService>.value(value: ScoreService()),
        ChangeNotifierProvider<AchievementService>.value(
          value: AchievementService.instance,
        ),
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ChangeNotifierProvider<MusicPlayerService>.value(
          value: MusicPlayerService(),
        ),
        ChangeNotifierProvider<VideoDownloadManager>.value(
          value: VideoDownloadManager(),
        ),
        ChangeNotifierProvider<NotificationProvider>(
          create: (_) => NotificationProvider(),
        ),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final adaptiveDesignSize = (w > 600 && h > 0)
              ? Size(w, h)
              : const Size(375, 812);
          return ScreenUtilInit(
            designSize: adaptiveDesignSize,
            minTextAdapt: true,
            splitScreenMode: true,
            useInheritedMediaQuery: true,
            builder: (context, child) {
              return Consumer<ThemeProvider>(
                builder: (context, themeProvider, _) {
                  return MaterialApp(
                    title: 'GymAI Pro',
                    debugShowCheckedModeBanner: false,
                    scrollBehavior: WebInteraction.scrollBehavior,
                    navigatorKey: appNavigatorKey,
                    locale: const Locale('fa'),
                    builder: (context, child) {
                      final isDark =
                          Theme.of(context).brightness == Brightness.dark;
                      // Clamp system text scaling cleanly so layouts stay intact
                      // while remaining accessible.
                      final mq = MediaQuery.of(context);
                      final cappedScaler = mq.textScaler.clamp(
                        minScaleFactor: 0.9,
                        maxScaleFactor: 1.3,
                      );
                      return AnnotatedRegion<SystemUiOverlayStyle>(
                        value: AppTheme.systemOverlayStyleFor(
                          isDark ? Brightness.dark : Brightness.light,
                        ),
                        child: MediaQuery(
                          data: mq.copyWith(textScaler: cappedScaler),
                          child: ResponsiveBreakpoints.builder(
                            breakpoints: const [
                              Breakpoint(start: 0, end: 450, name: MOBILE),
                              Breakpoint(start: 451, end: 800, name: TABLET),
                              Breakpoint(start: 801, end: 1200, name: DESKTOP),
                              Breakpoint(
                                start: 1201,
                                end: double.infinity,
                                name: '4K',
                              ),
                            ],
                            child: ColoredBox(
                              color: isDark
                                  ? AppTheme.darkBackgroundColor
                                  : AppTheme.lightBackgroundColor,
                              child: AppUpdateCoordinator(
                                child: Stack(
                                  children: [
                                    SafeArea(
                                      top: false,
                                      child: Directionality(
                                        textDirection: TextDirection.rtl,
                                        child:
                                            child ??
                                            const Scaffold(
                                              body: SizedBox.expand(),
                                            ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      child: SafeArea(
                                        bottom: false,
                                        child: Align(
                                          alignment: Alignment.topCenter,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 560,
                                            ),
                                            child: const Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                OfflineBanner(),
                                                VpnWarningBanner(),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const IosPwaInstallBanner(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    localizationsDelegates: const [
                      GlobalMaterialLocalizations.delegate,
                      GlobalWidgetsLocalizations.delegate,
                      GlobalCupertinoLocalizations.delegate,
                    ],
                    supportedLocales: const [Locale('fa'), Locale('en')],
                    theme: AppTheme.lightTheme,
                    darkTheme: AppTheme.darkTheme,
                    themeMode: themeProvider.themeMode,
                    onGenerateRoute: RouteService.generateRoute,
                    // فقط یک مسیر اولیه بساز (نه استکِ پیش‌فرضِ «/»+«/main»)؛
                    // در غیر این‌صورت MainNavigationScreen دوبار ساخته می‌شود و همهٔ
                    // درخواست‌های شبکه (موزیک، تمرین، مربی، ویدیو) دوبار اجرا می‌شوند.
                    onGenerateInitialRoutes: (initialRouteName) =>
                        <Route<dynamic>>[
                          RouteService.generateRoute(
                            RouteSettings(name: initialRouteName),
                          ),
                        ],
                    initialRoute: widget.initialRoute,
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
