import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';

/// Legacy dialog wrapper backed by the flat token-based [GymDialog].
class GoldDialog extends StatelessWidget {
  const new({
    required this.title,
    required this.message,
    super.key,
    this.icon,
    this.additionalContent,
    this.actions,
    this.accentColor,
    this.showCloseButton = true,
    this.maxWidth,
  });

  final String title;
  final String message;
  final IconData? icon;
  final List<Widget>? additionalContent;
  final List<Widget>? actions;
  final Color? accentColor;
  final bool showCloseButton;
  final double? maxWidth;

  static Future<void> show({
    required BuildContext context,
    required String title,
    required String message,
    IconData? icon,
    List<Widget>? additionalContent,
    List<Widget>? actions,
    Color? accentColor,
    bool barrierDismissible = true,
    bool showCloseButton = true,
    double? maxWidth,
  }) {
    final extra = additionalContent;
    return GymDialog.show<void>(
      context: context,
      title: title,
      message: message,
      icon: icon,
      content: extra != null && extra.isNotEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: extra,
            )
          : null,
      actions: actions,
      accentColor: accentColor,
      barrierDismissible: barrierDismissible,
      showCloseButton: showCloseButton,
      maxWidth: maxWidth,
    );
  }

  @override
  Widget build(BuildContext context) {
    final extra = additionalContent;
    return GymDialog(
      title: title,
      message: message,
      icon: icon,
      content: extra != null && extra.isNotEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: extra,
            )
          : null,
      actions: actions,
      accentColor: accentColor,
      showCloseButton: showCloseButton,
      maxWidth: maxWidth,
    );
  }
}
