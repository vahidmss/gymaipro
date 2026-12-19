import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/utils/localized_digits.dart';

/// Pure Flutter 6-digit OTP input free of `pin_code_fields` / `material_ui`
/// runtime incompatibilities.
///
/// - Keeps external SMS/autofill [controller] alive across rebuilds & disposal.
/// - Converts Persian (`۰-۹`) and Arabic (`٠-٩`) digits to ASCII `0-9` live.
/// - Places a full-bounds real [TextField] over the 6 sculpted visual cells so
///   tapping any box reliably opens/re-opens the Android & iOS soft keyboard.
class AuthOtpField extends StatefulWidget {
  const new({
    required this.controller,
    required this.enabled,
    required this.onChanged,
    this.focusNode,
    this.autoFocus = true,
    this.onSubmitted,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final bool autoFocus;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AuthOtpField> createState() => _AuthOtpFieldState();
}

class _AuthOtpFieldState extends State<AuthOtpField> {
  static const int _codeLength = 6;

  FocusNode? _ownedFocusNode;
  String _lastSanitizedText = '';
  bool _syncingController = false;

  FocusNode get _effectiveFocusNode => widget.focusNode ?? _ownedFocusNode!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _ownedFocusNode = FocusNode();
    }
    _attachController(widget.controller);
    _effectiveFocusNode.addListener(_handleFocusOrTextChange);

    if (widget.autoFocus && widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.enabled) return;
        _requestKeyboardFocus();
      });
    }
  }

  @override
  void didUpdateWidget(covariant AuthOtpField oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocusNode)?.removeListener(
        _handleFocusOrTextChange,
      );
      if (widget.focusNode == null && _ownedFocusNode == null) {
        _ownedFocusNode = FocusNode();
      } else if (widget.focusNode != null && _ownedFocusNode != null) {
        _ownedFocusNode!.dispose();
        _ownedFocusNode = null;
      }
      _effectiveFocusNode.addListener(_handleFocusOrTextChange);
    }

    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      _attachController(widget.controller);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _effectiveFocusNode.removeListener(_handleFocusOrTextChange);
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  void _attachController(TextEditingController controller) {
    _lastSanitizedText = _sanitizeDigits(controller.text);
    controller.addListener(_handleControllerChanged);
  }

  String _sanitizeDigits(String raw) {
    final ascii = toLatinDigits(raw).replaceAll(RegExp('[^0-9]'), '');
    if (ascii.length <= _codeLength) return ascii;
    return ascii.substring(0, _codeLength);
  }

  void _handleControllerChanged() {
    if (!mounted || _syncingController) return;

    final raw = widget.controller.text;
    final sanitized = _sanitizeDigits(raw);

    if (raw != sanitized) {
      _syncingController = true;
      widget.controller.value = TextEditingValue(
        text: sanitized,
        selection: TextSelection.collapsed(offset: sanitized.length),
      );
      _syncingController = false;
    }

    if (sanitized != _lastSanitizedText) {
      _lastSanitizedText = sanitized;
      widget.onChanged(sanitized);
    }
    setState(() {});
  }

  void _handleFocusOrTextChange() {
    if (mounted) {
      setState(() {});
    }
  }

  void _requestKeyboardFocus() {
    if (!mounted || !widget.enabled) return;
    if (!_effectiveFocusNode.hasFocus) {
      FocusScope.of(context).requestFocus(_effectiveFocusNode);
    }
    if (!kIsWeb) {
      // Ensure Android/iOS soft keyboard re-opens even if focus was retained
      // after the user dismissed the keyboard with the system back button.
      unawaited(
        SystemChannels.textInput
            .invokeMethod<void>('TextInput.show')
            .catchError((Object _) {}),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final duration = GymMotion.durationOf(context, GymMotion.fast);
    final curve = GymMotion.curveOf(context);

    final code = _sanitizeDigits(widget.controller.text);
    final hasFocus = _effectiveFocusNode.hasFocus && widget.enabled;
    final activeIndex = code.length >= _codeLength
        ? _codeLength - 1
        : code.length;

    return Semantics(
      label: 'کد تایید ۶ رقمی',
      textField: true,
      child: SizedBox(
        height: 56,
        child: Stack(
          alignment: Alignment.center,
          children: [
            IgnorePointer(
              child: Row(
                children: [
                  for (var i = 0; i < _codeLength; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: AnimatedContainer(
                        duration: duration,
                        curve: curve,
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: (hasFocus && i == activeIndex)
                              ? t.accentSoft
                              : t.surface,
                          borderRadius: GymRadius.radiusSm,
                          border: Border.all(
                            width: (hasFocus && i == activeIndex) ? 1.6 : 1,
                            color: (hasFocus && i == activeIndex)
                                ? t.accent
                                : (i < code.length ? t.accentBorder : t.border),
                          ),
                        ),
                        child: i < code.length
                            ? Text(
                                code[i],
                                style: GymTypography.heading.tabular.copyWith(
                                  fontSize: 22,
                                  color: t.textPrimary,
                                  height: 1,
                                ),
                              )
                            : (hasFocus && i == activeIndex)
                            ? DecoratedBox(
                                decoration: BoxDecoration(
                                  color: t.inkAccent,
                                  borderRadius: GymRadius.pill,
                                ),
                                child: const SizedBox(width: 2, height: 22),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Positioned.fill(
              child: TextField(
                controller: widget.controller,
                focusNode: _effectiveFocusNode,
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.oneTimeCode],
                autocorrect: false,
                enableSuggestions: false,
                showCursor: false,
                cursorColor: Colors.transparent,
                maxLength: _codeLength,
                maxLengthEnforcement: MaxLengthEnforcement.none,
                inputFormatters: const <TextInputFormatter>[
                  _PersianAwareOtpInputFormatter(maxLength: _codeLength),
                ],
                style: const TextStyle(
                  color: Colors.transparent,
                  fontSize: 22,
                  height: 1,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  filled: false,
                  counterText: '',
                  contentPadding: EdgeInsets.zero,
                ),
                onTap: _requestKeyboardFocus,
                onSubmitted: (value) {
                  widget.onSubmitted?.call(_sanitizeDigits(value));
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Converts Persian/Arabic numerals to ASCII `0-9`, strips all non-digits,
/// and enforces [maxLength] so any keyboard or pasted SMS code works smoothly.
class _PersianAwareOtpInputFormatter extends TextInputFormatter {
  const new({required this.maxLength});

  final int maxLength;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final ascii = toLatinDigits(newValue.text).replaceAll(RegExp('[^0-9]'), '');
    final clamped = ascii.length > maxLength
        ? ascii.substring(0, maxLength)
        : ascii;
    return TextEditingValue(
      text: clamped,
      selection: TextSelection.collapsed(offset: clamped.length),
    );
  }
}
