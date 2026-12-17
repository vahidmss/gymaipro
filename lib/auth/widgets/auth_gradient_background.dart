import 'package:flutter/material.dart';
import 'package:gymaipro/auth/widgets/auth_otp_field.dart';
import 'package:gymaipro/design_system/icons/gym_icons.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// پس‌زمینهٔ تخت و تمیز برای صفحات احراز هویت بر پایهٔ توکن‌های طراحی.
class AuthGradientBackground extends StatelessWidget {
  const AuthGradientBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (child == null) {
      return ColoredBox(color: t.bg);
    }
    return ColoredBox(
      color: t.bg,
      child: ReadingColumn(
        maxWidth: 440,
        alignment: AlignmentDirectional.center,
        child: child!,
      ),
    );
  }
}

/// لوگوی سبک بدون گلو و سایهٔ سنگین.
class AuthLogo extends StatelessWidget {
  const AuthLogo({super.key, this.size});

  final double? size;

  @override
  Widget build(BuildContext context) {
    final s = size ?? 76;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Image.asset(
      'images/GYMAI_logo_transparent.png',
      height: s,
      width: s,
      fit: BoxFit.contain,
      cacheWidth: (s * dpr).round(),
      cacheHeight: (s * dpr).round(),
    );
  }
}

/// ظرف تخت و بدون قاب اضافی برای فرم‌های احراز هویت.
class AuthCard extends StatelessWidget {
  const AuthCard({required this.child, super.key, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    if (padding == null) return child;
    return Padding(padding: padding!, child: child);
  }
}

/// دکمهٔ اصلی تخت با کنتراست استاندارد توکن‌ها.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: t.accent,
          disabledBackgroundColor: t.accent.withValues(alpha: 0.45),
          foregroundColor: t.onAccent,
          disabledForegroundColor: t.onAccent.withValues(alpha: 0.7),
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: const RoundedRectangleBorder(
            borderRadius: GymRadius.radiusSm,
          ),
        ),
        child: loading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  valueColor: AlwaysStoppedAnimation<Color>(t.onAccent),
                ),
              )
            : Text(
                label,
                style: GymTypography.control.copyWith(color: t.onAccent),
              ),
      ),
    );
  }
}

InputDecoration authFieldDecoration(
  BuildContext context, {
  required String label,
  String? hint,
  IconData? icon,
}) {
  final t = context.tokens;
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: GymTypography.meta.copyWith(color: t.textSecondary),
    floatingLabelStyle: GymTypography.metaStrong.copyWith(color: t.inkAccent),
    hintStyle: GymTypography.body.copyWith(color: t.textTertiary),
    errorStyle: GymTypography.meta.copyWith(color: t.danger.fg),
    prefixIcon: icon == null
        ? null
        : Icon(icon, color: t.textSecondary, size: 20),
    filled: true,
    fillColor: t.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    enabledBorder: OutlineInputBorder(
      borderRadius: GymRadius.radiusSm,
      borderSide: BorderSide(color: t.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: GymRadius.radiusSm,
      borderSide: BorderSide(color: t.accent, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: GymRadius.radiusSm,
      borderSide: BorderSide(color: t.danger.fg),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: GymRadius.radiusSm,
      borderSide: BorderSide(color: t.danger.fg, width: 1.5),
    ),
  );
}

/// دکمهٔ بازگشت سبک برای صفحات OTP.
class AuthBackButton extends StatelessWidget {
  const AuthBackButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return IconButton(
      tooltip: 'بازگشت',
      onPressed: onPressed,
      icon: Icon(GymIcons.back, color: t.textPrimary, size: 22),
    );
  }
}

String formatAuthPhoneDisplay(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  var normalized = digits;
  if (normalized.startsWith('98') && normalized.length >= 12) {
    normalized = '0${normalized.substring(2)}';
  } else if (normalized.length == 10) {
    normalized = '0$normalized';
  }
  if (normalized.length != 11) return GymNumbers.digits(raw);
  final spaced =
      '${normalized.substring(0, 4)} ${normalized.substring(4, 7)} ${normalized.substring(7)}';
  return GymNumbers.digits(spaced);
}

/// بدنهٔ مشترک صفحهٔ OTP — تخت، خوانا، بدون تزئینات اضافی.
class AuthOtpBody extends StatelessWidget {
  const AuthOtpBody({
    required this.phoneNumber,
    required this.otpController,
    required this.onChanged,
    required this.onVerify,
    required this.verifyLabel,
    required this.loading,
    required this.canResend,
    required this.remainingTime,
    required this.onResend,
    super.key,
    this.errorMessage,
    this.enabled = true,
  });

  final String phoneNumber;
  final TextEditingController otpController;
  final ValueChanged<String> onChanged;
  final VoidCallback onVerify;
  final String verifyLabel;
  final bool loading;
  final bool canResend;
  final int remainingTime;
  final VoidCallback onResend;
  final String? errorMessage;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final countdown = GymNumbers.timer(Duration(seconds: remainingTime));

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            GymSpacing.xxl,
            keyboardOpen ? GymSpacing.sm : GymSpacing.xl,
            GymSpacing.xxl,
            GymSpacing.xxl,
          ),
          child: ReadingColumn(
            maxWidth: 440,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'کد تایید را وارد کنید',
                    style: GymTypography.heroDisplay.copyWith(
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: GymSpacing.sm),
                  Text.rich(
                    TextSpan(
                      style: GymTypography.body.copyWith(
                        color: t.textSecondary,
                      ),
                      children: [
                        const TextSpan(text: 'کد ۶ رقمی ارسال‌شده به '),
                        TextSpan(
                          text: '\u2066${formatAuthPhoneDisplay(phoneNumber)}\u2069',
                          style: GymTypography.bodyStrong.tabular.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                        const TextSpan(text: ' را وارد کنید.'),
                      ],
                    ),
                  ),
                  SizedBox(height: keyboardOpen ? GymSpacing.xl : GymSpacing.xxxl),
                  AutofillGroup(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: AuthOtpField(
                        controller: otpController,
                        enabled: enabled && !loading,
                        onChanged: onChanged,
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: GymMotion.durationOf(
                      context,
                      GymMotion.standardDuration,
                    ),
                    curve: GymMotion.curveOf(context),
                    child: errorMessage == null
                        ? const SizedBox(height: GymSpacing.xl)
                        : Padding(
                            padding: const EdgeInsets.only(
                              top: GymSpacing.md,
                              bottom: GymSpacing.sm,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.circleAlert,
                                  size: 16,
                                  color: t.danger.fg,
                                ),
                                const SizedBox(width: GymSpacing.xs + 2),
                                Expanded(
                                  child: Text(
                                    errorMessage!,
                                    style: GymTypography.meta.copyWith(
                                      color: t.danger.fg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                  const SizedBox(height: GymSpacing.sm),
                  AuthPrimaryButton(
                    label: verifyLabel,
                    loading: loading,
                    onPressed: onVerify,
                  ),
                  const SizedBox(height: GymSpacing.lg),
                  Center(
                    child: canResend
                        ? TextButton(
                            onPressed: loading ? null : onResend,
                            style: TextButton.styleFrom(
                              foregroundColor: t.inkAccent,
                              minimumSize: const Size(0, 44),
                            ),
                            child: Text(
                              'ارسال مجدد کد',
                              style: GymTypography.metaStrong.copyWith(
                                color: t.inkAccent,
                              ),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: GymSpacing.sm,
                            ),
                            child: Text(
                              'ارسال مجدد تا $countdown',
                              style: GymTypography.meta.tabular.copyWith(
                                color: t.textSecondary,
                              ),
                            ),
                          ),
                  ),
                  SizedBox(height: keyboardOpen ? GymSpacing.sm : GymSpacing.xxl),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
