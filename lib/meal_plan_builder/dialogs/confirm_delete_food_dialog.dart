import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

class ConfirmDeleteFoodDialogMealPlanBuilder extends StatelessWidget {
  const ConfirmDeleteFoodDialogMealPlanBuilder({
    required this.foodTitle,
    required this.isSupplement,
    super.key,
  });

  final String foodTitle;
  final bool isSupplement;

  static Future<bool?> show(
    BuildContext context, {
    required String foodTitle,
    required bool isSupplement,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDeleteFoodDialogMealPlanBuilder(
        foodTitle: foodTitle,
        isSupplement: isSupplement,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: GymDialog(
        title: 'حذف ${isSupplement ? 'مکمل' : 'غذا'}',
        message: 'آیا از حذف «$foodTitle» اطمینان دارید؟',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(
              foregroundColor: t.textSecondary,
              textStyle: GymTypography.control,
            ),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: t.danger.fg,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: GymTypography.control,
            ),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }
}
