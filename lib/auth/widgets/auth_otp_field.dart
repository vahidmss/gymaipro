import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:pin_code_fields/pin_code_fields.dart';

/// Keeps the screen's SMS/autofill controller alive across the PIN widget lifecycle.
class AuthOtpField extends StatefulWidget {
  const AuthOtpField({
    required this.controller,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<AuthOtpField> createState() => _AuthOtpFieldState();
}

class _AuthOtpFieldState extends State<AuthOtpField> {
  late PinInputController _pinController;

  @override
  void initState() {
    super.initState();
    _pinController = PinInputController(textController: widget.controller);
  }

  @override
  void didUpdateWidget(covariant AuthOtpField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _pinController.dispose();
      _pinController = PinInputController(textController: widget.controller);
    }
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PinInput(
      length: 6,
      pinController: _pinController,
      enabled: widget.enabled,
      autoFocus: true,
      enableAutofill: true,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: widget.onChanged,
      builder: (context, cells) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: cells
            .map(
              (cell) => AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 44.w,
                height: 54.h,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: cell.isFocused
                      ? AppTheme.goldColor.withValues(alpha: 0.1)
                      : context.surfaceElevated,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    width: 1.2,
                    color: cell.isFocused || cell.isFilled
                        ? AppTheme.goldColor
                        : context.separatorColor,
                  ),
                ),
                child: Text(
                  cell.character ?? (cell.isFocused ? '|' : ''),
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 22.sp,
                    fontWeight: FontWeight.w800,
                    color: context.textColor,
                    height: 1,
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}
