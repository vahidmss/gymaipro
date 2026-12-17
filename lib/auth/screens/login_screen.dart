import 'package:flutter/material.dart';
import 'package:gymaipro/auth/screens/login_otp_verification_screen.dart';
import 'package:gymaipro/auth/services/auth_service.dart';
import 'package:gymaipro/auth/utils/otp_autofill_helper.dart';
import 'package:gymaipro/auth/utils/phone_utils.dart';
import 'package:gymaipro/auth/widgets/auth_gradient_background.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/core/web_interaction.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/services/otp_service.dart';
import 'package:gymaipro/utils/text_controller_utils.dart';
import 'package:gymaipro/utils/widget_safety_utils.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  final _phoneFocusNode = FocusNode();
  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    try {
      _phoneFocusNode.dispose();
    } catch (e) {
      debugPrint('Error disposing controllers: $e');
    }
    super.dispose();
  }

  void _onPhoneFieldTap() {
    if (_isDisposed || !mounted) return;
    try {
      if (!_phoneFocusNode.hasFocus) {
        _phoneFocusNode.requestFocus();
      }
    } catch (e) {
      debugPrint('Error requesting focus: $e');
    }
  }

  Future<void> _sendOTP() async {
    if (!_formKey.currentState!.validate()) return;
    if (!mounted) return;

    WidgetSafetyUtils.safeSetState(this, () {
      _isLoading = true;
      _error = null;
    });

    try {
      if (!_phoneController.isSafe) {
        if (mounted) {
          WidgetSafetyUtils.safeSetState(this, () {
            _isLoading = false;
            _error = 'خطا در پردازش شماره موبایل';
          });
        }
        return;
      }

      final normalizedPhone = PhoneUtils.normalize(_phoneController.safeText);
      if (!_isDisposed && _phoneController.isSafe && mounted) {
        _phoneController.safeSetText(normalizedPhone);
      }

      if (!mounted) return;
      final authService = AuthService();
      final userExists = await authService.doesUserExist(normalizedPhone);

      if (!mounted) return;
      if (!userExists) {
        WidgetSafetyUtils.safeSetState(this, () {
          _error =
              'کاربری با این شماره موبایل یافت نشد. لطفاً ابتدا ثبت‌نام کنید.';
          _isLoading = false;
        });
        return;
      }

      if (!mounted) return;
      await OtpAutofillHelper.primeNativeListener();
      final success = await OTPService.sendOTP(normalizedPhone);

      if (!mounted) return;
      if (success) {
        if (mounted && !_isDisposed) {
          _isDisposed = true;
          WidgetSafetyUtils.safeSetState(this, () {});

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              WidgetSafetyUtils.safeNavigate(
                context,
                () => LoginOTPVerificationScreen(
                  phoneNumber: normalizedPhone,
                ),
              );
            }
          });
        }
      } else {
        WidgetSafetyUtils.safeSetState(this, () {
          _error = 'خطا در ارسال کد تایید؛ لطفاً دوباره تلاش کنید.';
        });
        WidgetSafetyUtils.safeShowSnackBar(
          context,
          'خطا در ارسال کد تایید؛ لطفاً دوباره تلاش کنید.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      debugPrint('Error in _sendOTP: $e');
      final message = GymErrorCopy.from(
        e,
        fallback: 'خطا در ارسال کد تایید؛ لطفاً دوباره تلاش کنید.',
      );
      WidgetSafetyUtils.safeSetState(this, () {
        _error = message;
      });
      WidgetSafetyUtils.safeShowSnackBar(context, message);
    } finally {
      if (mounted) {
        WidgetSafetyUtils.safeSetState(this, () => _isLoading = false);
      }
    }
  }

  Future<void> _login() async {
    if (_formKey.currentState!.validate()) {
      _error = null;
      await _sendOTP();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || _isDisposed) return;

        _isDisposed = true;
        WidgetSafetyUtils.safeSetState(this, () {});

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            WidgetSafetyUtils.safePushReplacementNamed(
              context,
              '/welcome',
              arguments: {'jumpToLastPage': true},
            );
          }
        });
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
                physics: WebInteraction.listScrollPhysics,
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
                          Container(
                            height: 112,
                            decoration: BoxDecoration(
                              color: const Color(0xFF0A0B0E),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: t.isDark
                                    ? const Color(0x4DF2B738)
                                    : const Color(0x59C79221),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.asset(
                                  'images/ai_coach_stage_v2.jpg',
                                  fit: BoxFit.cover,
                                  alignment: Alignment.topCenter,
                                  errorBuilder: (_, _, _) => const ColoredBox(
                                    color: Color(0xFF0A0B0E),
                                  ),
                                ),
                                const IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Color(0x260A0B0E),
                                          Color(0xCC0A0B0E),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Center(
                                  child: Image.asset(
                                    'images/logofordarkmode.png',
                                    height: 36,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) =>
                                        const AuthLogo(size: 56),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: GymSpacing.xxl),
                        ],
                        Text(
                          'ورود به حساب',
                          style: GymTypography.heroDisplay.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                        const SizedBox(height: GymSpacing.sm),
                        Text(
                          'شماره موبایل خود را وارد کنید تا کد تایید ارسال شود.',
                          style: GymTypography.body.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                        SizedBox(
                          height: isKeyboardOpen ? GymSpacing.xl : GymSpacing.xxxl,
                        ),
                        AuthCard(child: _buildLoginForm(t)),
                        const SizedBox(height: GymSpacing.xl),
                        Center(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: () {
                              if (_isDisposed) return;
                              _isDisposed = true;
                              WidgetSafetyUtils.safeSetState(this, () {});
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) {
                                  WidgetSafetyUtils.safePushReplacementNamed(
                                    context,
                                    '/register',
                                  );
                                }
                              });
                            },
                            child: Text.rich(
                              TextSpan(
                                style: GymTypography.meta.copyWith(
                                  color: t.textSecondary,
                                ),
                                children: [
                                  const TextSpan(
                                    text: 'حساب کاربری ندارید؟ ',
                                  ),
                                  TextSpan(
                                    text: 'ثبت‌نام کنید',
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

  Widget _buildLoginForm(GymTokens t) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: _onPhoneFieldTap,
            child: _isDisposed || !_phoneController.isSafe
                ? const SizedBox.shrink()
                : TextFormField(
                    controller: _phoneController,
                    focusNode: _phoneFocusNode,
                    style: GymTypography.body.tabular.copyWith(
                      color: t.textPrimary,
                    ),
                    decoration: authFieldDecoration(
                      context,
                      label: 'شماره موبایل',
                      hint: 'مثلاً ۰۹۱۲۳۴۵۶۷۸۹',
                      icon: LucideIcons.smartphone,
                    ),
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) {
                      if (!_isLoading) _login();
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
          if (_error != null) ...[
            const SizedBox(height: GymSpacing.md),
            Row(
              children: [
                Icon(
                  LucideIcons.circleAlert,
                  size: 16,
                  color: t.danger.fg,
                ),
                const SizedBox(width: GymSpacing.xs + 2),
                Expanded(
                  child: Text(
                    _error!,
                    style: GymTypography.meta.copyWith(color: t.danger.fg),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: GymSpacing.xl),
          AuthPrimaryButton(
            label: 'دریافت کد تایید',
            loading: _isLoading,
            onPressed: _login,
          ),
        ],
      ),
    );
  }
}
