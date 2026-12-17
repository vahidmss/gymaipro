import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/auth/services/auth_service.dart';
import 'package:gymaipro/auth/utils/otp_autofill_helper.dart';
import 'package:gymaipro/auth/utils/phone_utils.dart';
import 'package:gymaipro/auth/widgets/auth_gradient_background.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/screens/otp_verification_screen.dart';
import 'package:gymaipro/services/connectivity_service.dart';
import 'package:gymaipro/services/otp_service.dart';
import 'package:gymaipro/utils/text_controller_utils.dart';
import 'package:gymaipro/utils/username_validator.dart';
import 'package:gymaipro/utils/widget_safety_utils.dart';
import 'package:gymaipro/widgets/safe_text_field.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isLoading = false;
  bool _isCheckingUsername = false;
  String? _usernameError;

  final _usernameFocusNode = FocusNode();
  final _phoneFocusNode = FocusNode();

  Timer? _debounceTimer;
  static const _debounceDuration = Duration(milliseconds: 500);

  static const String _kUsernameCheckRetryMessage =
      'اتصال طول کشید یا خطا در بررسی. لمس کنید برای تلاش مجدد';

  StreamSubscription<bool>? _connectivitySub;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _connectivitySub =
        ConnectivityService.instance.isConnectedStream.listen((online) {
      if (online &&
          mounted &&
          !_isDisposed &&
          !_isCheckingUsername &&
          _usernameError == _kUsernameCheckRetryMessage &&
          _usernameController.isSafe &&
          _usernameController.safeText.length >= 3) {
        _checkUsername();
      }
    });
  }

  @override
  void dispose() {
    debugPrint('RegisterScreen: dispose called');
    _isDisposed = true;
    _debounceTimer?.cancel();
    _connectivitySub?.cancel();
    try {
      _usernameFocusNode.dispose();
      _phoneFocusNode.dispose();
    } catch (e) {
      debugPrint('Error disposing focus nodes: $e');
    }
    super.dispose();
  }

  Future<void> _checkUsername() async {
    if (_isDisposed || !mounted || !_usernameController.isSafe) return;
    if (_usernameController.safeText.isEmpty) return;

    final username = _usernameController.safeText;
    if (username.length < 3) {
      if (mounted) {
        WidgetSafetyUtils.safeSetState(this, () {
          _usernameError = null;
        });
      }
      return;
    }

    if (mounted) {
      WidgetSafetyUtils.safeSetState(this, () {
        _isCheckingUsername = true;
        _usernameError = null;
      });
    }

    try {
      if (_isDisposed || !mounted || !_usernameController.isSafe) return;
      final isUnique = await AuthService()
          .isUsernameUnique(_usernameController.safeText)
          .timeout(
            const Duration(seconds: 8),
            onTimeout: () => throw TimeoutException('Username check'),
          );
      if (!isUnique && mounted && !_isDisposed) {
        WidgetSafetyUtils.safeSetState(this, () {
          _usernameError = 'این نام کاربری قبلاً استفاده شده است';
        });
      }
    } on TimeoutException {
      if (mounted && !_isDisposed) {
        WidgetSafetyUtils.safeSetState(this, () {
          _usernameError = _kUsernameCheckRetryMessage;
        });
      }
    } on BackendException catch (e) {
      if (mounted && !_isDisposed) {
        WidgetSafetyUtils.safeSetState(this, () {
          _usernameError = e.message;
        });
      }
    } catch (e) {
      if (mounted && !_isDisposed) {
        WidgetSafetyUtils.safeSetState(this, () {
          _usernameError = _kUsernameCheckRetryMessage;
        });
      }
    } finally {
      if (!_isDisposed && mounted) {
        WidgetSafetyUtils.safeSetState(this, () => _isCheckingUsername = false);
      }
    }
  }

  void _onUsernameChanged(String value) {
    if (_isDisposed || !mounted) return;
    _debounceTimer?.cancel();

    final formatError = UsernameValidator.validate(value);
    if (formatError != null && mounted && !_isDisposed) {
      WidgetSafetyUtils.safeSetState(this, () {
        _usernameError = formatError;
      });
      return;
    }

    if (_usernameError != null && mounted && !_isDisposed) {
      WidgetSafetyUtils.safeSetState(this, () {
        _usernameError = null;
      });
    }

    if (value.length < 3) return;

    _debounceTimer = Timer(_debounceDuration, () {
      if (!_isDisposed && mounted && _usernameController.isSafe) {
        _checkUsername();
      }
    });
  }

  void _onPhoneFieldTap() {
    if (_isDisposed || !mounted) return;
    try {
      if (!_phoneFocusNode.hasFocus) {
        _phoneFocusNode.requestFocus();
      }
    } catch (e) {
      debugPrint('Error requesting phone focus: $e');
    }
  }

  void _onUsernameFieldTap() {
    if (_isDisposed || !mounted) return;
    try {
      if (!_usernameFocusNode.hasFocus) {
        _usernameFocusNode.requestFocus();
      }
    } catch (e) {
      debugPrint('Error requesting username focus: $e');
    }
  }

  Future<void> _sendOTP() async {
    if (!_formKey.currentState!.validate()) return;
    if (_usernameError != null) return;
    if (!mounted) return;

    WidgetSafetyUtils.safeSetState(this, () => _isLoading = true);
    try {
      if (!_phoneController.isSafe || !_usernameController.isSafe) {
        if (mounted) {
          WidgetSafetyUtils.safeSetState(this, () => _isLoading = false);
        }
        return;
      }
      final normalizedPhone = PhoneUtils.normalize(_phoneController.safeText);
      final username = _usernameController.safeText;

      if (!mounted) return;
      late final bool userExists;
      try {
        userExists = await AuthService().doesUserExist(normalizedPhone);
      } on BackendException catch (e) {
        if (!mounted) return;
        WidgetSafetyUtils.safeShowSnackBar(context, e.message);
        WidgetSafetyUtils.safeSetState(this, () => _isLoading = false);
        return;
      }
      if (!mounted) return;
      if (userExists) {
        WidgetSafetyUtils.safeShowSnackBar(
          context,
          'کاربر با این شماره موبایل قبلاً ثبت‌نام کرده است',
        );
        WidgetSafetyUtils.safeSetState(this, () => _isLoading = false);
        return;
      }

      if (!mounted) return;
      await OtpAutofillHelper.primeNativeListener();
      final success = await OTPService.sendOTP(normalizedPhone);

      if (!mounted) return;
      if (!success) {
        WidgetSafetyUtils.safeShowSnackBar(
          context,
          'خطا در ارسال کد تایید؛ لطفاً دوباره تلاش کنید.',
        );
        WidgetSafetyUtils.safeSetState(this, () => _isLoading = false);
        return;
      }

      if (mounted && !_isDisposed) {
        _isDisposed = true;
        WidgetSafetyUtils.safeSetState(this, () {});

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            WidgetSafetyUtils.safeNavigateReplacement(
              context,
              () => OTPVerificationScreen(
                phoneNumber: normalizedPhone,
                username: username,
              ),
            );
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      debugPrint('RegisterScreen: Error in _sendOTP: $e');
      WidgetSafetyUtils.safeShowSnackBar(
        context,
        GymErrorCopy.from(
          e,
          fallback: 'خطا در ارسال کد تایید؛ لطفاً دوباره تلاش کنید.',
        ),
      );
    } finally {
      if (mounted) {
        WidgetSafetyUtils.safeSetState(this, () => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_isDisposed) {
          if (context.mounted) Navigator.of(context).pop();
          return;
        }

        if ((!_usernameController.isSafe ||
                _usernameController.safeText.isEmpty) &&
            (!_phoneController.isSafe || _phoneController.safeText.isEmpty)) {
          if (context.mounted) Navigator.of(context).pop();
          return;
        }

        final shouldPop = await GymDialog.show<bool>(
          context: context,
          title: 'خروج از ثبت‌نام',
          message: 'آیا مطمئن هستید که می‌خواهید از ثبت‌نام خارج شوید؟',
          icon: LucideIcons.logOut,
          accentColor: t.warning.fg,
          cancelLabel: 'انصراف',
          onCancel: () => Navigator.of(context).pop(false),
          primaryLabel: 'خروج',
          onPrimary: () {
            if (_usernameController.isSafe) {
              _usernameController.safeClear();
            }
            if (_phoneController.isSafe) _phoneController.safeClear();
            WidgetSafetyUtils.safePop(context, true);
          },
        );

        if ((shouldPop ?? false) && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: t.bg,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
              final verticalPad = isKeyboardOpen ? GymSpacing.lg : GymSpacing.xxxl;

              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: GymSpacing.xxl,
                  vertical: verticalPad,
                ),
                child: ReadingColumn(
                  maxWidth: 440,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - (verticalPad * 2))
                          .clamp(0.0, double.infinity),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!isKeyboardOpen) ...[
                          const Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: AuthLogo(size: 64),
                          ),
                          const SizedBox(height: GymSpacing.xl),
                        ],
                        Text(
                          'ساخت حساب کاربری',
                          style: GymTypography.heroDisplay.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                        const SizedBox(height: GymSpacing.sm),
                        Text(
                          'نام کاربری و شماره موبایل خود را برای ثبت‌نام وارد کنید.',
                          style: GymTypography.body.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                        SizedBox(
                          height: isKeyboardOpen ? GymSpacing.xl : GymSpacing.xxxl,
                        ),
                        AuthCard(child: _buildRegisterForm(t)),
                        const SizedBox(height: GymSpacing.xl),
                        Center(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: () {
                              if (!mounted) return;
                              Navigator.pushReplacementNamed(context, '/login');
                            },
                            child: Text.rich(
                              TextSpan(
                                style: GymTypography.meta.copyWith(
                                  color: t.textSecondary,
                                ),
                                children: [
                                  const TextSpan(
                                    text: 'قبلاً ثبت‌نام کرده‌اید؟ ',
                                  ),
                                  TextSpan(
                                    text: 'وارد شوید',
                                    style: GymTypography.metaStrong.copyWith(
                                      color: t.inkAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildRegisterForm(GymTokens t) {
    final usernameDeco = authFieldDecoration(
      context,
      label: 'نام کاربری',
      hint: 'نام کاربری خود را وارد کنید',
      icon: LucideIcons.user,
    ).copyWith(
      errorText: _usernameError == _kUsernameCheckRetryMessage
          ? 'بررسی نام کاربری زمان‌بر شد.'
          : _usernameError,
      suffixIcon: _isCheckingUsername
          ? Padding(
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(t.accent),
                ),
              ),
            )
          : null,
    );

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: _onUsernameFieldTap,
            child: SafeTextFormField(
              controller: _usernameController,
              focusNode: _usernameFocusNode,
              style: GymTypography.body.copyWith(color: t.textPrimary),
              decoration: usernameDeco,
              inputFormatters: [
                UsernameInputFormatter(),
                LengthLimitingTextInputFormatter(30),
              ],
              validator: UsernameValidator.validate,
              onChanged: _onUsernameChanged,
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (_) => _phoneFocusNode.requestFocus(),
            ),
          ),
          if (_usernameError == _kUsernameCheckRetryMessage)
            Padding(
              padding: const EdgeInsets.only(top: GymSpacing.xs + 2),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: InkWell(
                  onTap: _isCheckingUsername ? null : _checkUsername,
                  borderRadius: GymRadius.radiusSm,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: GymSpacing.xs + 2,
                      horizontal: GymSpacing.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.refreshCw,
                          size: 16,
                          color: t.inkAccent,
                        ),
                        const SizedBox(width: GymSpacing.xs + 2),
                        Text(
                          'تلاش مجدد',
                          style: GymTypography.metaStrong.copyWith(
                            color: t.inkAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: GymSpacing.lg),
          GestureDetector(
            onTap: _onPhoneFieldTap,
            child: SafeTextFormField(
              controller: _phoneController,
              focusNode: _phoneFocusNode,
              style: GymTypography.body.tabular.copyWith(color: t.textPrimary),
              decoration: authFieldDecoration(
                context,
                label: 'شماره موبایل',
                hint: 'مثلاً ۰۹۱۲۳۴۵۶۷۸۹',
                icon: LucideIcons.smartphone,
              ),
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) {
                if (!_isDisposed && !_isLoading && !_isCheckingUsername) {
                  _sendOTP();
                }
              },
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'لطفاً شماره موبایل را وارد کنید';
                }
                if (!PhoneUtils.isValid(PhoneUtils.normalize(value))) {
                  return 'شماره موبایل معتبر نیست';
                }
                return null;
              },
            ),
          ),
          const SizedBox(height: GymSpacing.xl),
          AuthPrimaryButton(
            label: 'ارسال کد تایید',
            loading: _isLoading || _isCheckingUsername,
            onPressed: _sendOTP,
          ),
        ],
      ),
    );
  }
}
