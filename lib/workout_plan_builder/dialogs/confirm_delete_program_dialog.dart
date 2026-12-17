import 'package:flutter/material.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/workout_plan_builder/models/workout_program.dart';

class ConfirmDeleteProgramDialog extends StatelessWidget {
  const ConfirmDeleteProgramDialog({
    required this.program,
    required this.onDelete,
    super.key,
  });

  final WorkoutProgram program;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return GymDialog(
      title: 'حذف برنامه',
      content: Text(
        'آیا از حذف برنامه «${program.name}» اطمینان دارید؟',
        style: GymTypography.body.copyWith(color: t.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: t.textSecondary,
            textStyle: GymTypography.control,
          ),
          child: const Text('انصراف'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: t.danger.fg,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: GymTypography.control,
          ),
          onPressed: () async {
            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            navigator.pop();
            showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (ctx) {
                final dt = ctx.tokens;
                return GymDialog(
                  title: 'حذف برنامه',
                  content: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: dt.accent,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'در حال حذف برنامه...',
                          style: GymTypography.body.copyWith(
                            color: dt.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
            try {
              await onDelete();
              if (navigator.mounted && navigator.canPop()) {
                navigator.pop();
              }
              if (messenger.mounted) {
                messenger.showSnackBar(
                  const SnackBar(content: Text('برنامه با موفقیت حذف شد')),
                );
              }
            } on Object catch (error) {
              if (navigator.mounted && navigator.canPop()) {
                navigator.pop();
              }
              if (messenger.mounted) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(GymErrorCopy.from(error)),
                    backgroundColor: t.danger.fg,
                    duration: const Duration(seconds: 4),
                  ),
                );
              }
            }
          },
          child: const Text('حذف'),
        ),
      ],
    );
  }
}
