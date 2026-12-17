import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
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
    final t = context.tokens;
    final duration = GymMotion.durationOf(context, GymMotion.fast);
    final curve = GymMotion.curveOf(context);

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
        children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, maxHeight: 56),
                child: AspectRatio(
                  aspectRatio: 0.84,
                  child: AnimatedContainer(
                    duration: duration,
                    curve: curve,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cells[i].isFocused ? t.accentSoft : t.surface,
                      borderRadius: GymRadius.radiusSm,
                      border: Border.all(
                        width: cells[i].isFocused ? 1.5 : 1,
                        color: cells[i].isFocused
                            ? t.accent
                            : (cells[i].isFilled ? t.accentBorder : t.border),
                      ),
                    ),
                    child: Text(
                      cells[i].character ?? (cells[i].isFocused ? '|' : ''),
                      style: GymTypography.heading.tabular.copyWith(
                        fontSize: 22,
                        color: cells[i].character != null
                            ? t.textPrimary
                            : t.inkAccent,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
