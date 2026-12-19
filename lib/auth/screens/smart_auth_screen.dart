import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/auth/screens/profile_completion_screen.dart';
import 'package:gymaipro/auth/services/smart_auth_gateway.dart';
import 'package:gymaipro/auth/utils/otp_autofill_helper.dart';
import 'package:gymaipro/auth/utils/phone_utils.dart';
import 'package:gymaipro/auth/widgets/smart_auth_backdrop.dart';
import 'package:gymaipro/auth/widgets/smart_auth_step_views.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/splash/gym_splash_emblem.dart';
import 'package:gymaipro/design_system/icons/gym_icons.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_theme.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/services/connectivity_service.dart';
import 'package:sms_autofill/sms_autofill.dart' as sms;

/// Stages inside the unified passwordless authentication flow.
enum SmartAuthStep { phone, otp, username }

/// Unified Smart Auth screen merging Login & Registration into one seamless
/// phone-first SMS OTP experience.
///
/// 1. User enters their Iranian mobile number (no pre-OTP `check-user` leak).
/// 2. Backend verifies the 6-digit OTP and auto-detects `isNewUser`.
/// 3. Existing users enter the app immediately; new users pick a unique
///    backend-safe username and continue cleanly into [ProfileCompletionScreen].
class SmartAuthScreen extends StatefulWidget {
  const new({
    this.gateway = const DefaultSmartAuthGateway(),
    this.initialStep = SmartAuthStep.phone,
    this.initialPhone = '',
    this.showStageTexture = true,
    this.enableSmsAutofill = true,
    this.onExistingUserSignedIn,
    this.onNewUserReadyForProfile,
    super.key,
  });

  final SmartAuthGateway gateway;
  final SmartAuthStep initialStep;
  final String initialPhone;
  final bool showStageTexture;
  final bool enableSmsAutofill;
  final VoidCallback? onExistingUserSignedIn;
  final void Function(String phone, String username)? onNewUserReadyForProfile;

  @override
  State<SmartAuthScreen> createState() => _SmartAuthScreenState();
}

class _SmartAuthScreenState extends State<SmartAuthScreen> {
  static const Duration _usernameDebounceDuration = Duration(milliseconds: 420);
  static const String _usernameRetryMsg =
      'بررسی نام کاربری ناموفق بود؛ برای تلاش مجدد لمس کنید.';

  late SmartAuthStep _step;
  late String _verifiedPhone;

  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();

  final FocusNode _phoneFocusNode = FocusNode();
  final FocusNode _otpFocusNode = FocusNode();
  final FocusNode _usernameFocusNode = FocusNode();

  bool _isBusy = false;
  bool _isPhoneValid = false;
  String? _phoneError;

  // OTP state — countdown isolated in a ValueNotifier so ticking every second
  // never rebuilds the full screen or disrupts OTP keyboard input.
  Timer? _resendTimer;
  final ValueNotifier<int> _remainingSeconds = ValueNotifier<int>(60);
  String? _otpError;
  StreamSubscription<String>? _smsCodeSub;
  bool _smsListenerActive = false;

  // Username state (new users only)
  Timer? _usernameDebounce;
  StreamSubscription<bool>? _connectivitySub;
  bool _isCheckingUsername = false;
  bool _isUsernameAvailable = false;
  String? _usernameError;
  int _usernameCheckGeneration = 0;

  @override
  void initState() {
    super.initState();
    _step = widget.initialStep;
    _verifiedPhone = widget.initialPhone.isEmpty
        ? ''
        : PhoneUtils.normalize(widget.initialPhone);
    if (_verifiedPhone.isNotEmpty) {
      _phoneController.text = _verifiedPhone;
      _isPhoneValid = PhoneUtils.isValid(_verifiedPhone);
    }

    if (_step == SmartAuthStep.otp) {
      _startResendTimer(60);
      _startSmsAutofill();
    }

    _connectivitySub = ConnectivityService.instance.isConnectedStream.listen((
      online,
    ) {
      if (online &&
          mounted &&
          _step == SmartAuthStep.username &&
          _usernameError == _usernameRetryMsg &&
          !_isCheckingUsername) {
        unawaited(_checkUsernameAvailability(_usernameController.text.trim()));
      }
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _usernameDebounce?.cancel();
    unawaited(_connectivitySub?.cancel());
    _stopSmsAutofill();
    _remainingSeconds.dispose();
    _phoneFocusNode.dispose();
    _otpFocusNode.dispose();
    _usernameFocusNode.dispose();
    _phoneController.dispose();
    _usernameController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startSmsAutofill() {
    if (!widget.enableSmsAutofill || _smsListenerActive) return;
    _smsListenerActive = true;
    _smsCodeSub = sms.SmsAutoFill().code.listen(_onSmsCodeReceived);
    unawaited(
      Future<void>(() async {
        try {
          await OtpAutofillHelper.fetchAppSignature();
          await sms.SmsAutoFill()
              .listenForCode(
                smsCodeRegexPattern: OtpAutofillHelper.smsCodeRegexPattern,
              )
              .timeout(const Duration(seconds: 3), onTimeout: () {});
        } on Object catch (e) {
          debugPrint('SmartAuth SMS autofill init error: $e');
        }
      }),
    );
  }

  void _stopSmsAutofill() {
    if (!_smsListenerActive) return;
    _smsListenerActive = false;
    unawaited(_smsCodeSub?.cancel());
    _smsCodeSub = null;
    unawaited(
      sms.SmsAutoFill()
          .unregisterListener()
          .timeout(const Duration(seconds: 2), onTimeout: () {})
          .catchError((Object _) {}),
    );
  }

  void _onSmsCodeReceived(String rawSms) {
    if (!mounted || _step != SmartAuthStep.otp) return;
    final digits = OtpAutofillHelper.extractDigits(rawSms);
    if (digits == null || digits.length != OtpAutofillHelper.codeLength) return;

    _otpController.value = TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
    setState(() => _otpError = null);

    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (mounted && _step == SmartAuthStep.otp && !_isBusy) {
        unawaited(_verifyOtp());
      }
    });
  }

  void _startResendTimer(int seconds) {
    _resendTimer?.cancel();
    _remainingSeconds.value = seconds > 0 ? seconds : 0;
    if (seconds <= 0) return;

    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final next = _remainingSeconds.value - 1;
      if (next <= 0) {
        timer.cancel();
        _remainingSeconds.value = 0;
      } else {
        _remainingSeconds.value = next;
      }
    });
  }

  void _onPhoneChanged(String raw) {
    final normalized = PhoneUtils.normalize(raw);
    final valid = PhoneUtils.isValid(normalized);
    if (valid != _isPhoneValid || _phoneError != null) {
      setState(() {
        _isPhoneValid = valid;
        _phoneError = null;
      });
    }
  }

  Future<void> _sendOtp() async {
    if (_isBusy) return;

    final raw = _phoneController.text.trim();
    if (raw.isEmpty) {
      setState(() => _phoneError = 'لطفاً شماره موبایل خود را وارد کنید.');
      return;
    }

    final normalized = PhoneUtils.normalize(raw);
    if (!PhoneUtils.isValid(normalized)) {
      setState(
        () => _phoneError = 'شماره موبایل معتبر نیست (مثال: 09123456789).',
      );
      return;
    }

    _phoneController.value = TextEditingValue(
      text: normalized,
      selection: TextSelection.collapsed(offset: normalized.length),
    );

    setState(() {
      _isBusy = true;
      _phoneError = null;
      _isPhoneValid = true;
    });

    final outcome = await widget.gateway.sendOtp(normalized);
    if (!mounted) return;

    if (!outcome.success) {
      setState(() {
        _isBusy = false;
        _phoneError =
            outcome.errorMessage ??
            'ارسال کد تایید انجام نشد؛ لطفاً دوباره تلاش کنید.';
      });
      return;
    }

    _otpController.clear();
    setState(() {
      _isBusy = false;
      _verifiedPhone = normalized;
      _otpError = null;
      _step = SmartAuthStep.otp;
    });
    _startResendTimer(outcome.resendCooldownSeconds);
    _startSmsAutofill();
  }

  Future<void> _resendOtp() async {
    if (_isBusy || _remainingSeconds.value > 0) return;
    setState(() {
      _isBusy = true;
      _otpError = null;
    });
    _otpController.clear();

    final outcome = await widget.gateway.sendOtp(_verifiedPhone);
    if (!mounted) return;

    if (!outcome.success) {
      setState(() {
        _isBusy = false;
        _otpError =
            outcome.errorMessage ?? 'ارسال مجدد کد انجام نشد؛ دوباره تلاش کنید.';
      });
      return;
    }

    if (widget.enableSmsAutofill) {
      _stopSmsAutofill();
      _startSmsAutofill();
    }

    setState(() => _isBusy = false);
    _startResendTimer(outcome.resendCooldownSeconds);
  }

  void _onOtpChanged(String value) {
    if (_otpError != null) {
      setState(() => _otpError = null);
    }
    if (value.trim().length == OtpAutofillHelper.codeLength && !_isBusy) {
      Future<void>.delayed(const Duration(milliseconds: 140), () {
        if (mounted &&
            _step == SmartAuthStep.otp &&
            !_isBusy &&
            _otpController.text.trim().length == OtpAutofillHelper.codeLength) {
          unawaited(_verifyOtp());
        }
      });
    }
  }

  Future<void> _verifyOtp() async {
    if (_isBusy) return;
    FocusScope.of(context).unfocus();

    final otpCode = _otpController.text.trim();
    if (otpCode.length != OtpAutofillHelper.codeLength) {
      setState(() => _otpError = 'لطفاً کد ۶ رقمی را کامل وارد کنید.');
      return;
    }

    setState(() {
      _isBusy = true;
      _otpError = null;
    });

    final outcome = await widget.gateway.verifyOtp(_verifiedPhone, otpCode);
    if (!mounted) return;

    if (!outcome.success) {
      setState(() {
        _isBusy = false;
        _otpError = outcome.errorMessage ?? 'کد وارد شده صحیح نیست.';
      });
      return;
    }

    _resendTimer?.cancel();
    _stopSmsAutofill();

    if (outcome.isNewUser || outcome.needsUsernameSetup) {
      setState(() {
        _isBusy = false;
        _usernameError = null;
        _isUsernameAvailable = false;
        _step = SmartAuthStep.username;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _step == SmartAuthStep.username) {
          _usernameFocusNode.requestFocus();
        }
      });
      return;
    }

    final signedIn = await widget.gateway.finalizeExistingUserSignIn(
      _verifiedPhone,
    );
    if (!mounted) return;

    if (!signedIn) {
      setState(() {
        _isBusy = false;
        _otpError = 'خطا در تکمیل ورود؛ لطفاً دوباره تلاش کنید.';
      });
      return;
    }

    if (widget.onExistingUserSignedIn != null) {
      widget.onExistingUserSignedIn!();
      return;
    }

    enterMainAppAfterAuth(context);
  }

  void _onUsernameChanged(String raw) {
    _usernameDebounce?.cancel();
    _usernameCheckGeneration++;
    final value = raw.trim();

    if (value.isEmpty) {
      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = false;
        _usernameError = null;
      });
      return;
    }

    final validationError = SmartUsernameRules.validate(value);
    if (validationError != null) {
      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = false;
        _usernameError = value.length >= 3 ? validationError : null;
      });
      return;
    }

    setState(() {
      _isCheckingUsername = true;
      _isUsernameAvailable = false;
      _usernameError = null;
    });

    _usernameDebounce = Timer(_usernameDebounceDuration, () {
      if (mounted && _step == SmartAuthStep.username) {
        unawaited(_checkUsernameAvailability(value));
      }
    });
  }

  Future<bool> _checkUsernameAvailability(String username) async {
    final generation = ++_usernameCheckGeneration;
    setState(() {
      _isCheckingUsername = true;
      _isUsernameAvailable = false;
      _usernameError = null;
    });

    try {
      final unique = await widget.gateway.checkUsernameUnique(username);
      if (!mounted || generation != _usernameCheckGeneration) return false;

      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = unique;
        _usernameError = unique
            ? null
            : 'این نام کاربری قبلاً انتخاب شده است.';
      });
      return unique;
    } on BackendException catch (e) {
      if (!mounted || generation != _usernameCheckGeneration) return false;
      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = false;
        _usernameError = e.message;
      });
      return false;
    } on Object catch (_) {
      if (!mounted || generation != _usernameCheckGeneration) return false;
      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = false;
        _usernameError = _usernameRetryMsg;
      });
      return false;
    }
  }

  Future<void> _submitUsername() async {
    if (_isBusy || _isCheckingUsername) return;
    FocusScope.of(context).unfocus();

    final username = _usernameController.text.trim();
    final validationError = SmartUsernameRules.validate(username);
    if (validationError != null) {
      setState(() {
        _isUsernameAvailable = false;
        _usernameError = validationError;
      });
      return;
    }

    if (!_isUsernameAvailable) {
      final unique = await _checkUsernameAvailability(username);
      if (!mounted || !unique) return;
    }

    setState(() => _isBusy = true);

    if (widget.onNewUserReadyForProfile != null) {
      widget.onNewUserReadyForProfile!(_verifiedPhone, username);
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ProfileCompletionScreen(
          phoneNumber: _verifiedPhone,
          username: username,
        ),
      ),
    );
  }

  void _handleBack() {
    if (_isBusy) return;

    switch (_step) {
      case SmartAuthStep.phone:
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          Navigator.of(context).pushReplacementNamed(
            '/welcome',
            arguments: const <String, dynamic>{'jumpToLastPage': true},
          );
        }
      case SmartAuthStep.otp:
        _resendTimer?.cancel();
        _stopSmsAutofill();
        setState(() {
          _otpError = null;
          _step = SmartAuthStep.phone;
        });
      case SmartAuthStep.username:
        _usernameDebounce?.cancel();
        setState(() {
          _usernameError = null;
          _step = SmartAuthStep.phone;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final reduceMotion = GymMotion.reduceMotion(context);
    final switchDuration = GymMotion.durationOf(
      context,
      GymMotion.emphasizedDuration,
    );

    final overlayStyle = SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: t.bgDeep,
      systemNavigationBarIconBrightness: Brightness.light,
    );

    return Theme(
      data: GymTheme.dark,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.3,
          child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _handleBack();
            },
            child: Directionality(
              textDirection: GymTypography.direction,
              child: Scaffold(
                backgroundColor: t.bg,
                // Keep backdrop completely stationary while soft keyboard animates.
                resizeToAvoidBottomInset: false,
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    SmartAuthBackdrop(
                      showStageTexture: widget.showStageTexture,
                    ),
                    SafeArea(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isWide = constraints.maxWidth >= 760;
                          final isCompact = constraints.maxHeight < 640;

                          return Column(
                            children: [
                              _buildTopBar(t: t, isWide: isWide),
                              Expanded(
                                child: _KeyboardInsetScrollHost(
                                  horizontalPadding: GymSpacing.xxl,
                                  topPadding: isCompact
                                      ? GymSpacing.lg
                                      : GymSpacing.xxxl,
                                  bottomBasePadding: GymSpacing.xxxl,
                                  child: ReadingColumn(
                                    maxWidth: 440,
                                    child: RepaintBoundary(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: const BorderRadius.all(
                                            Radius.circular(GymRadius.lg),
                                          ),
                                          gradient: const LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Color(0xF0151820),
                                              Color(0xF50F1116),
                                              Color(0xFA0A0C10),
                                            ],
                                          ),
                                          border: Border.all(
                                            color: t.accentFill.withValues(
                                              alpha: 0.22,
                                            ),
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.34,
                                              ),
                                              blurRadius: 10,
                                              offset: const Offset(0, 6),
                                            ),
                                          ],
                                        ),
                                        child: Padding(
                                          padding: EdgeInsets.all(
                                            isCompact
                                                ? GymSpacing.xl
                                                : GymSpacing.xxl,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              if (_step !=
                                                  SmartAuthStep.phone) ...[
                                                SmartAuthStepRail(
                                                  currentStep: _step.index,
                                                  totalSteps:
                                                      _step ==
                                                          SmartAuthStep.username
                                                      ? 3
                                                      : 2,
                                                ),
                                                const SizedBox(
                                                  height: GymSpacing.xl,
                                                ),
                                              ],
                                              AnimatedSwitcher(
                                                duration: switchDuration,
                                                switchInCurve: GymMotion.curve,
                                                switchOutCurve: GymMotion.curve,
                                                transitionBuilder:
                                                    (child, animation) {
                                                      if (reduceMotion) {
                                                        return child;
                                                      }
                                                      return FadeTransition(
                                                        opacity: animation,
                                                        child: child,
                                                      );
                                                    },
                                                child: KeyedSubtree(
                                                  key: ValueKey<SmartAuthStep>(
                                                    _step,
                                                  ),
                                                  child: _buildActiveStep(),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveStep() {
    switch (_step) {
      case SmartAuthStep.phone:
        return SmartAuthPhoneStep(
          controller: _phoneController,
          focusNode: _phoneFocusNode,
          isValidPhone: _isPhoneValid,
          isLoading: _isBusy,
          errorMessage: _phoneError,
          onChanged: _onPhoneChanged,
          onSubmit: () => unawaited(_sendOtp()),
        );
      case SmartAuthStep.otp:
        return SmartAuthOtpStep(
          phoneNumber: _verifiedPhone,
          otpController: _otpController,
          otpFocusNode: _otpFocusNode,
          isLoading: _isBusy,
          remainingSecondsListenable: _remainingSeconds,
          errorMessage: _otpError,
          onOtpChanged: _onOtpChanged,
          onVerify: () => unawaited(_verifyOtp()),
          onResend: () => unawaited(_resendOtp()),
          onEditPhone: _handleBack,
        );
      case SmartAuthStep.username:
        return SmartAuthUsernameStep(
          phoneNumber: _verifiedPhone,
          controller: _usernameController,
          focusNode: _usernameFocusNode,
          isChecking: _isCheckingUsername,
          isAvailable: _isUsernameAvailable,
          isSubmitting: _isBusy,
          errorMessage: _usernameError,
          canRetryCheck: _usernameError == _usernameRetryMsg,
          onChanged: _onUsernameChanged,
          onRetryCheck: () => unawaited(
            _checkUsernameAvailability(_usernameController.text.trim()),
          ),
          onSubmit: () => unawaited(_submitUsername()),
        );
    }
  }

  Widget _buildTopBar({
    required GymTokens t,
    required bool isWide,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? GymSpacing.xxxl : GymSpacing.lg,
        vertical: GymSpacing.sm,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: _isBusy ? null : _handleBack,
            tooltip: 'بازگشت',
            style: IconButton.styleFrom(
              minimumSize: const Size(44, 44),
              foregroundColor: t.textPrimary,
            ),
            icon: const Icon(GymIcons.back, size: 22),
          ),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const GymBarbellMark(size: 26),
                const SizedBox(width: GymSpacing.sm),
                Flexible(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text.rich(
                      TextSpan(
                        style: GymTypography.brandWordmark.copyWith(
                          fontSize: 17,
                          letterSpacing: -0.3,
                          color: t.textPrimary,
                        ),
                        children: [
                          const TextSpan(text: 'GymAI '),
                          TextSpan(
                            text: 'Pro',
                            style: TextStyle(color: t.inkAccent),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}

/// Isolates `MediaQuery.viewInsetsOf` updates so the full-screen backdrop never
/// rebuilds or resizes during soft-keyboard slide animations.
class _KeyboardInsetScrollHost extends StatelessWidget {
  const new({
    required this.horizontalPadding,
    required this.topPadding,
    required this.bottomBasePadding,
    required this.child,
  });

  final double horizontalPadding;
  final double topPadding;
  final double bottomBasePadding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const ClampingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        topPadding,
        horizontalPadding,
        bottomBasePadding + keyboardInset,
      ),
      child: child,
    );
  }
}
