import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';

/// Helper برای نمایش AlertDialog های رسپانسیو و مینیمال
class ResponsiveDialog {
  /// نمایش یک AlertDialog ساده و رسپانسیو بر پایه [GymDialog]
  static Future<T?> showAlert<T>({
    required BuildContext context,
    required String title,
    required String content,
    String? confirmText,
    String? cancelText,
    VoidCallback? onConfirm,
    VoidCallback? onCancel,
    bool barrierDismissible = true,
    Color? accentColor,
  }) {
    return GymDialog.show<T>(
      context: context,
      title: title,
      message: content,
      primaryLabel: confirmText,
      onPrimary: onConfirm,
      cancelLabel: cancelText,
      onCancel: onCancel,
      barrierDismissible: barrierDismissible,
      accentColor: accentColor,
    );
  }
}
