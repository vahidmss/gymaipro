import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/auth/widgets/auth_otp_field.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Formats an 11-digit Iranian phone (`09123456789`) as LTR-isolated
/// `۰۹۱۲ ۳۴۵ ۶۷۸۹` so BiDi ordering never reverses digits inside RTL copy.
String _formatLtrPersianPhone(String normalizedPhone) {
  final digits = normalizedPhone.replaceAll(RegExp('[^0-9]'), '');
  final spaced = digits.length == 11
      ? '${digits.substring(0, 4)} ${digits.substring(4, 7)} ${digits.substring(7)}'
      : normalizedPhone;
  return '\u2066${GymNumbers.digits(spaced)}\u2069';
}

/// Backend-aligned username validation matching `RegisterDto` (`/^[a-zA-Z0-9_]{3,20}$/`).
abstract final class SmartUsernameRules {
  static final RegExp _persianPattern = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
  );
  static final RegExp _allowedPattern = RegExp(r'^[a-zA-Z0-9_]+$');
  static final RegExp _fullPattern = RegExp(r'^[a-zA-Z][a-zA-Z0-9_]{2,19}$');

  static String? validate(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) {
      return 'لطفاً یک نام کاربری انگلیسی وارد کنید.';
    }
    if (_persianPattern.hasMatch(value)) {
      return 'نام کاربری فقط باید با حروف انگلیسی نوشته شود.';
    }
    if (value.contains(RegExp(r'\s'))) {
      return 'نام کاربری نمی‌تواند فاصله داشته باشد.';
    }
    if (!_allowedPattern.hasMatch(value)) {
      return 'فقط حروف انگلیسی، اعداد و زیرخط (_) مجاز است.';
    }
    if (!RegExp('^[a-zA-Z]').hasMatch(value)) {
      return 'نام کاربری باید با حرف انگلیسی شروع شود.';
    }
    if (value.length < 3) {
      return 'نام کاربری باید حداقل ۳ کاراکتر باشد.';
    }
    if (value.length > 20) {
      return 'نام کاربری نمی‌تواند بیشتر از ۲۰ کاراکتر باشد.';
    }
    if (!_fullPattern.hasMatch(value)) {
      return 'فرمت نام کاربری معتبر نیست.';
    }
    return null;
  }
}

/// Shared primary Championship Gold button for smart auth steps.
class SmartAuthPrimaryButton extends StatelessWidget {
  const new({
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.trailingIcon = LucideIcons.arrowLeft,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: t.accentFill,
          foregroundColor: t.onAccent,
          disabledBackgroundColor: t.accentFill.withValues(alpha: 0.42),
          disabledForegroundColor: t.onAccent.withValues(alpha: 0.72),
          elevation: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(GymRadius.sm)),
          ),
          textStyle: GymTypography.control,
        ),
        child: loading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: t.onAccent,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (trailingIcon != null) ...[
                    const SizedBox(width: GymSpacing.sm),
                    Icon(trailingIcon, size: 18),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Inline semantic error callout that animates cleanly without keyboard jank.
class SmartAuthErrorBanner extends StatelessWidget {
  const new({
    required this.message,
    this.onTap,
    super.key,
  });

  final String? message;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final duration = GymMotion.durationOf(context, GymMotion.interactive);

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: GymMotion.curve,
      switchOutCurve: GymMotion.curve,
      child: message == null
          ? const SizedBox.shrink(key: ValueKey<String>('no_error'))
          : Padding(
              key: ValueKey<String>(message!),
              padding: const EdgeInsets.only(top: GymSpacing.md),
              child: GestureDetector(
                onTap: onTap,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.danger.bg,
                    borderRadius: GymRadius.radiusSm,
                    border: Border.all(color: t.danger.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: GymSpacing.md,
                      vertical: GymSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.circleAlert,
                          size: 18,
                          color: t.danger.fg,
                        ),
                        const SizedBox(width: GymSpacing.sm),
                        Expanded(
                          child: Text(
                            message!,
                            style: GymTypography.meta.copyWith(
                              color: t.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Sculpted dark obsidian input decoration shared by phone & username steps.
InputDecoration _smartAuthFieldDecoration({
  required String hint,
  required IconData prefixIcon,
  Widget? suffixIcon,
}) {
  const t = GymTokens.dark;
  return InputDecoration(
    hintText: hint,
    hintStyle: GymTypography.body.copyWith(color: t.textDisabled),
    prefixIcon: Icon(prefixIcon, color: t.textSecondary, size: 20),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: t.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    enabledBorder: OutlineInputBorder(
      borderRadius: GymRadius.radiusSm,
      borderSide: BorderSide(color: t.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: GymRadius.radiusSm,
      borderSide: BorderSide(color: t.accentFill, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: GymRadius.radiusSm,
      borderSide: BorderSide(color: t.danger.fg),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: GymRadius.radiusSm,
      borderSide: BorderSide(color: t.danger.fg, width: 1.5),
    ),
    counterText: '',
  );
}

/// Step 1: Unified mobile number entry for both login and new account signup.
class SmartAuthPhoneStep extends StatelessWidget {
  const new({
    required this.controller,
    required this.focusNode,
    required this.isValidPhone,
    required this.isLoading,
    required this.errorMessage,
    required this.onChanged,
    required this.onSubmit,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isValidPhone;
  final bool isLoading;
  final String? errorMessage;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'ورود یا ثبت‌نام',
          style: GymTypography.heroDisplay.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: GymSpacing.sm),
        Text(
          'شماره موبایل خود را وارد کنید؛ اگر حساب نداشته باشید، به‌صورت خودکار ساخته می‌شود.',
          style: GymTypography.body.copyWith(color: t.textSecondary),
        ),
        const SizedBox(height: GymSpacing.xxxl),
        Text(
          'شماره موبایل',
          style: GymTypography.metaStrong.copyWith(color: t.textSecondary),
        ),
        const SizedBox(height: GymSpacing.sm),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            key: const ValueKey<String>('smart_auth_phone_field'),
            controller: controller,
            focusNode: focusNode,
            enabled: !isLoading,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.telephoneNumber],
            style: GymTypography.bodyStrong.copyWith(
              fontSize: 17,
              color: t.textPrimary,
              letterSpacing: 0.8,
              fontFeatures: GymTypography.tabularFeatures,
            ),
            decoration: _smartAuthFieldDecoration(
              hint: '09123456789',
              prefixIcon: LucideIcons.smartphone,
              suffixIcon: isValidPhone
                  ? Icon(
                      LucideIcons.circleCheck,
                      size: 20,
                      color: t.success.fg,
                    )
                  : null,
            ),
            onChanged: onChanged,
            onSubmitted: (_) => onSubmit(),
          ),
        ),
        SmartAuthErrorBanner(message: errorMessage),
        const SizedBox(height: GymSpacing.xxl),
        SmartAuthPrimaryButton(
          key: const ValueKey<String>('smart_auth_send_otp_btn'),
          label: 'دریافت کد تایید',
          loading: isLoading,
          onPressed: onSubmit,
        ),
        const SizedBox(height: GymSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.shieldCheck, size: 15, color: t.textTertiary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'ورود سریع با کد پیامکی · بدون نیاز به رمز عبور',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.meta.copyWith(color: t.textTertiary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Step 2: 6-digit SMS OTP verification with auto-detect & edit-phone shortcut.
class SmartAuthOtpStep extends StatelessWidget {
  const new({
    required this.phoneNumber,
    required this.otpController,
    required this.otpFocusNode,
    required this.isLoading,
    required this.remainingSecondsListenable,
    required this.errorMessage,
    required this.onOtpChanged,
    required this.onVerify,
    required this.onResend,
    required this.onEditPhone,
    super.key,
  });

  final String phoneNumber;
  final TextEditingController otpController;
  final FocusNode otpFocusNode;
  final bool isLoading;
  final ValueListenable<int> remainingSecondsListenable;
  final String? errorMessage;
  final ValueChanged<String> onOtpChanged;
  final VoidCallback onVerify;
  final VoidCallback onResend;
  final VoidCallback onEditPhone;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final formattedPhone = _formatLtrPersianPhone(phoneNumber);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'کد تایید را وارد کنید',
          style: GymTypography.heroDisplay.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: GymSpacing.sm),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: GymSpacing.sm,
          runSpacing: 4,
          children: [
            Text(
              'کد ۶ رقمی به شماره $formattedPhone ارسال شد.',
              style: GymTypography.body.copyWith(color: t.textSecondary),
            ),
            InkWell(
              onTap: isLoading ? null : onEditPhone,
              borderRadius: const BorderRadius.all(Radius.circular(8)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'ویرایش شماره',
                  style: GymTypography.metaStrong.copyWith(
                    color: t.inkAccent,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: GymSpacing.xxxl),
        AutofillGroup(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: AuthOtpField(
              controller: otpController,
              focusNode: otpFocusNode,
              enabled: !isLoading,
              onChanged: onOtpChanged,
              onSubmitted: (_) => onVerify(),
            ),
          ),
        ),
        SmartAuthErrorBanner(message: errorMessage),
        const SizedBox(height: GymSpacing.xl),
        Center(
          child: ValueListenableBuilder<int>(
            valueListenable: remainingSecondsListenable,
            builder: (context, remainingSeconds, _) {
              final canResend = remainingSeconds <= 0;
              if (canResend) {
                return TextButton.icon(
                  onPressed: isLoading ? null : onResend,
                  style: TextButton.styleFrom(
                    foregroundColor: t.inkAccent,
                    minimumSize: const Size(0, 44),
                  ),
                  icon: const Icon(LucideIcons.refreshCw, size: 16),
                  label: Text(
                    'ارسال مجدد کد',
                    style: GymTypography.metaStrong.copyWith(
                      color: t.inkAccent,
                    ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'ارسال مجدد تا ${GymNumbers.digits(remainingSeconds)} ثانیه دیگر',
                  style: GymTypography.meta.copyWith(
                    color: t.textTertiary,
                    fontFeatures: GymTypography.tabularFeatures,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: GymSpacing.lg),
        SmartAuthPrimaryButton(
          key: const ValueKey<String>('smart_auth_verify_otp_btn'),
          label: 'تایید و ادامه',
          loading: isLoading,
          onPressed: onVerify,
        ),
      ],
    );
  }
}

/// Step 3 (New users only): Pick a backend-safe unique English username.
class SmartAuthUsernameStep extends StatelessWidget {
  const new({
    required this.phoneNumber,
    required this.controller,
    required this.focusNode,
    required this.isChecking,
    required this.isAvailable,
    required this.isSubmitting,
    required this.errorMessage,
    required this.canRetryCheck,
    required this.onChanged,
    required this.onRetryCheck,
    required this.onSubmit,
    super.key,
  });

  final String phoneNumber;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isChecking;
  final bool isAvailable;
  final bool isSubmitting;
  final String? errorMessage;
  final bool canRetryCheck;
  final ValueChanged<String> onChanged;
  final VoidCallback onRetryCheck;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final formattedPhone = _formatLtrPersianPhone(phoneNumber);

    Widget? suffix;
    if (isChecking) {
      suffix = Padding(
        padding: const EdgeInsets.all(14),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: t.accentFill,
          ),
        ),
      );
    } else if (isAvailable) {
      suffix = Icon(
        LucideIcons.circleCheck,
        size: 20,
        color: t.success.fg,
      );
    } else if (errorMessage != null) {
      suffix = Icon(
        LucideIcons.circleAlert,
        size: 20,
        color: t.danger.fg,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'انتخاب نام کاربری',
          style: GymTypography.heroDisplay.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: GymSpacing.sm),
        Text(
          'حساب جدید برای شماره $formattedPhone ساخته می‌شود. یک نام کاربری انگلیسی انتخاب کنید.',
          style: GymTypography.body.copyWith(color: t.textSecondary),
        ),
        const SizedBox(height: GymSpacing.xxxl),
        Text(
          'نام کاربری',
          style: GymTypography.metaStrong.copyWith(color: t.textSecondary),
        ),
        const SizedBox(height: GymSpacing.sm),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            key: const ValueKey<String>('smart_auth_username_field'),
            controller: controller,
            focusNode: focusNode,
            enabled: !isSubmitting,
            maxLength: 20,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.newUsername],
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9_]')),
            ],
            style: GymTypography.bodyStrong.copyWith(
              fontSize: 16,
              color: t.textPrimary,
              letterSpacing: 0.2,
            ),
            decoration: _smartAuthFieldDecoration(
              hint: 'مثلاً ali_fit99',
              prefixIcon: LucideIcons.atSign,
              suffixIcon: suffix,
            ),
            onChanged: onChanged,
            onSubmitted: (_) => onSubmit(),
          ),
        ),
        const SizedBox(height: GymSpacing.sm),
        if (isAvailable && errorMessage == null)
          Row(
            children: [
              Icon(LucideIcons.circleCheck, size: 15, color: t.success.fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'این نام کاربری آزاد است.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.metaStrong.copyWith(color: t.success.fg),
                ),
              ),
            ],
          )
        else
          Text(
            'حروف انگلیسی، اعداد و زیرخط (_) بین ۳ تا ۲۰ کاراکتر',
            style: GymTypography.meta.copyWith(color: t.textTertiary),
          ),
        SmartAuthErrorBanner(
          message: errorMessage,
          onTap: canRetryCheck ? onRetryCheck : null,
        ),
        const SizedBox(height: GymSpacing.xxl),
        SmartAuthPrimaryButton(
          key: const ValueKey<String>('smart_auth_complete_username_btn'),
          label: 'ادامه و تکمیل پروفایل',
          loading: isSubmitting,
          onPressed: isChecking ? null : onSubmit,
        ),
      ],
    );
  }
}

/// Subtle whisper-thin step progress rail visible once past the phone step.
class SmartAuthStepRail extends StatelessWidget {
  const new({
    required this.currentStep,
    required this.totalSteps,
    super.key,
  });

  final int currentStep;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final duration = GymMotion.durationOf(context, GymMotion.interactive);

    return Row(
      children: List<Widget>.generate(totalSteps, (index) {
        final isCurrent = index == currentStep;
        final isCompleted = index < currentStep;
        final color = isCurrent
            ? t.accentFill
            : (isCompleted ? t.accentBorder : t.borderSubtle);
        return Expanded(
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              end: index == totalSteps - 1 ? 0 : 6,
            ),
            child: AnimatedContainer(
              duration: duration,
              curve: GymMotion.curve,
              height: 3,
              decoration: BoxDecoration(
                color: color,
                borderRadius: GymRadius.pill,
              ),
            ),
          ),
        );
      }),
    );
  }
}
