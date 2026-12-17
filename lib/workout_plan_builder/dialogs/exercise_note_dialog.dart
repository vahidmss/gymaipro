import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/utils/text_controller_utils.dart';

class ExerciseNoteDialog extends StatefulWidget {
  const ExerciseNoteDialog({super.key, this.initialNote});

  final String? initialNote;

  @override
  State<ExerciseNoteDialog> createState() => _ExerciseNoteDialogState();
}

class _ExerciseNoteDialogState extends State<ExerciseNoteDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNote ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return GymDialog(
      title: 'یادداشت حرکت',
      showCloseButton: true,
      content: TextField(
        controller: _controller,
        maxLines: 4,
        minLines: 3,
        maxLength: 100,
        textDirection: TextDirection.rtl,
        style: GymTypography.body.copyWith(color: t.textPrimary),
        decoration: InputDecoration(
          hintText: 'یادداشت خود را وارد کنید (مثلاً: تمرکز روی بخش منفی)',
          hintStyle: GymTypography.body.copyWith(color: t.textTertiary),
          counterStyle: GymTypography.meta.copyWith(color: t.textTertiary),
          filled: true,
          fillColor: t.neutralFill,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: t.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: t.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: t.accent, width: 1.5),
          ),
          contentPadding: const EdgeInsets.all(12),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: t.textSecondary,
            textStyle: GymTypography.control,
          ),
          child: const Text('انصراف'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: t.accent,
            foregroundColor: t.onAccent,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: GymTypography.control,
          ),
          onPressed: () {
            if (_controller.isSafe) {
              Navigator.of(context).pop(_controller.safeText.trim());
            }
          },
          child: const Text('ثبت یادداشت'),
        ),
      ],
    );
  }
}
