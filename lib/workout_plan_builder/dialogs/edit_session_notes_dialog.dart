import 'package:flutter/material.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

class EditSessionNotesDialog extends StatefulWidget {
  const EditSessionNotesDialog({
    required this.sessionName,
    required this.onSave,
    super.key,
    this.initialNotes,
  });

  final String sessionName;
  final String? initialNotes;
  final void Function(String) onSave;

  @override
  State<EditSessionNotesDialog> createState() => _EditSessionNotesDialogState();
}

class _EditSessionNotesDialogState extends State<EditSessionNotesDialog> {
  late final TextEditingController _notesController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(text: widget.initialNotes ?? '');
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return GymDialog(
      title: 'توضیحات ${widget.sessionName}',
      showCloseButton: true,
      content: SizedBox(
        height: 170,
        child: TextField(
          controller: _notesController,
          maxLines: null,
          expands: true,
          textAlignVertical: TextAlignVertical.top,
          textDirection: TextDirection.rtl,
          style: GymTypography.body.copyWith(color: t.textPrimary),
          decoration: InputDecoration(
            hintText: 'توضیحات و نکات جلسه...',
            hintStyle: GymTypography.body.copyWith(color: t.textTertiary),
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
          onPressed: _isSaving ? null : _saveNotes,
          style: FilledButton.styleFrom(
            backgroundColor: t.accent,
            foregroundColor: t.onAccent,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: GymTypography.control,
          ),
          child: _isSaving
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: t.onAccent,
                    strokeWidth: 2,
                  ),
                )
              : const Text('ذخیره'),
        ),
      ],
    );
  }

  Future<void> _saveNotes() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    try {
      widget.onSave(_notesController.text.trim());
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('توضیحات با موفقیت ذخیره شد'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(GymErrorCopy.from(e)),
            backgroundColor: context.tokens.danger.fg,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}
