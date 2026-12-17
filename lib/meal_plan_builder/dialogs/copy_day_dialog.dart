import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CopyDayDialog extends StatefulWidget {
  const CopyDayDialog({
    required this.days,
    required this.currentDayIndex,
    super.key,
  });

  final List<String> days;
  final int currentDayIndex;

  @override
  State<CopyDayDialog> createState() => _CopyDayDialogState();
}

class _CopyDayDialogState extends State<CopyDayDialog> {
  final Set<int> _selectedTargetDays = {};

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: GymDialog(
        title: 'کپی وعده‌های یک روز',
        icon: LucideIcons.copy,
        showCloseButton: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'به کدام روزها کپی شود؟',
              style: GymTypography.body.copyWith(color: t.textSecondary),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var index = 0; index < widget.days.length; index++)
                  if (index != widget.currentDayIndex)
                    _DaySelectChip(
                      label: widget.days[index],
                      selected: _selectedTargetDays.contains(index),
                      onTap: () {
                        setState(() {
                          if (_selectedTargetDays.contains(index)) {
                            _selectedTargetDays.remove(index);
                          } else {
                            _selectedTargetDays.add(index);
                          }
                        });
                      },
                    ),
              ],
            ),
          ],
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
            onPressed: _selectedTargetDays.isEmpty
                ? null
                : () {
                    Navigator.of(context).pop({
                      'to': _selectedTargetDays.toList(),
                    });
                  },
            style: FilledButton.styleFrom(
              backgroundColor: t.accent,
              foregroundColor: t.onAccent,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: GymTypography.control,
            ),
            child: const Text('کپی'),
          ),
        ],
      ),
    );
  }
}

class _DaySelectChip extends StatelessWidget {
  const _DaySelectChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Material(
      color: selected ? t.accent : t.neutralFill,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? t.accent : t.border,
            ),
          ),
          child: Text(
            label,
            style: GymTypography.metaStrong.copyWith(
              color: selected ? t.onAccent : t.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
