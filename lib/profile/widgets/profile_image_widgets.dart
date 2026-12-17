import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/profile/models/picked_profile_image.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ProfileImageWidgets {
  static Widget buildImageOption({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Builder(
      builder: (context) {
        final t = context.tokens;
        return Material(
          color: t.neutralFill,
          borderRadius: GymRadius.radiusSm,
          child: InkWell(
            onTap: onTap,
            borderRadius: GymRadius.radiusSm,
            child: Container(
              padding: const EdgeInsets.all(GymSpacing.lg),
              decoration: BoxDecoration(
                borderRadius: GymRadius.radiusSm,
                border: Border.all(color: t.border),
              ),
              child: Column(
                children: [
                  Icon(icon, color: t.inkAccent, size: 28),
                  const SizedBox(height: GymSpacing.sm),
                  Text(
                    title,
                    style: GymTypography.bodyStrong.copyWith(
                      color: t.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static Widget buildDefaultAvatar() {
    return Builder(
      builder: (context) {
        final t = context.tokens;
        return Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            color: t.neutralFill,
            shape: BoxShape.circle,
            border: Border.all(color: t.border, width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.user, size: 42, color: t.textSecondary),
              const SizedBox(height: GymSpacing.xs),
              Text(
                'تصویر پروفایل',
                style: GymTypography.meta.copyWith(color: t.textSecondary),
              ),
            ],
          ),
        );
      },
    );
  }

  static Future<void> pickImageFromSource(
    ImageSource source,
    BuildContext context,
    void Function(PickedProfileImage image) onImageSelected,
  ) async {
    Navigator.pop(context);

    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 90,
      );

      if (image == null) return;
      if (!context.mounted) return;

      final croppedFile = await _cropImage(image.path, context);
      if (croppedFile == null) return;

      final bytes = await croppedFile.readAsBytes();
      if (bytes.isEmpty) return;

      onImageSelected(
        PickedProfileImage(
          bytes: bytes,
          fileName: 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      );
    } catch (e) {
      if (context.mounted) {
        final t = context.tokens;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              GymErrorCopy.from(
                e,
                fallback: 'انتخاب تصویر انجام نشد؛ دوباره تلاش کنید.',
              ),
              style: GymTypography.meta.copyWith(color: t.danger.fg),
            ),
            backgroundColor: t.danger.bg,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: GymRadius.radiusSm,
              side: BorderSide(color: t.danger.border),
            ),
          ),
        );
      }
    }
  }

  static Future<CroppedFile?> _cropImage(
    String imagePath,
    BuildContext context,
  ) async {
    final t = context.tokens;
    try {
      return await ImageCropper().cropImage(
        sourcePath: imagePath,
        maxWidth: 1024,
        maxHeight: 1024,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'برش تصویر پروفایل',
            toolbarColor: t.bgDeep,
            toolbarWidgetColor: t.textPrimary,
            backgroundColor: t.bgDeep,
            activeControlsWidgetColor: t.accent,
            cropFrameColor: t.accent,
            dimmedLayerColor: Colors.black.withValues(alpha: 0.45),
            cropStyle: CropStyle.circle,
            cropFrameStrokeWidth: 2,
            showCropGrid: false,
            lockAspectRatio: true,
            hideBottomControls: true,
            initAspectRatio: CropAspectRatioPreset.square,
          ),
          IOSUiSettings(
            title: 'برش تصویر پروفایل',
            doneButtonTitle: 'تایید',
            cancelButtonTitle: 'انصراف',
            aspectRatioLockEnabled: true,
            resetAspectRatioEnabled: false,
            aspectRatioPickerButtonHidden: true,
            hidesNavigationBar: false,
            cropStyle: CropStyle.circle,
          ),
          WebUiSettings(
            context: context,
            size: const CropperSize(width: 520, height: 520),
            dragMode: WebDragMode.crop,
            initialAspectRatio: 1,
            guides: false,
            center: true,
            highlight: true,
            background: true,
            movable: true,
            rotatable: false,
            scalable: true,
            zoomable: true,
          ),
        ],
      );
    } catch (e) {
      debugPrint('خطا در برش تصویر: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              GymErrorCopy.from(
                e,
                fallback: 'برش تصویر انجام نشد؛ دوباره تلاش کنید.',
              ),
              style: GymTypography.meta.copyWith(color: t.danger.fg),
            ),
            backgroundColor: t.danger.bg,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: GymRadius.radiusSm,
              side: BorderSide(color: t.danger.border),
            ),
          ),
        );
      }
      return null;
    }
  }

  static void showImagePickerBottomSheet(
    BuildContext context,
    void Function(ImageSource) onSourceSelected,
    VoidCallback onRemoveImage,
    bool hasImage,
  ) {
    final t = context.tokens;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(GymRadius.xl)),
      ),
      builder: (BuildContext sheetContext) {
        final st = sheetContext.tokens;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(GymSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: st.border,
                    borderRadius: GymRadius.pill,
                  ),
                ),
                const SizedBox(height: GymSpacing.xl),
                Text(
                  'انتخاب تصویر پروفایل',
                  style: GymTypography.heading.copyWith(color: st.textPrimary),
                ),
                const SizedBox(height: GymSpacing.xl),
                Row(
                  children: [
                    if (!kIsWeb)
                      Expanded(
                        child: buildImageOption(
                          icon: LucideIcons.camera,
                          title: 'دوربین',
                          onTap: () => onSourceSelected(ImageSource.camera),
                        ),
                      ),
                    if (!kIsWeb) const SizedBox(width: GymSpacing.md),
                    Expanded(
                      child: buildImageOption(
                        icon: LucideIcons.image,
                        title: kIsWeb ? 'انتخاب فایل' : 'گالری',
                        onTap: () => onSourceSelected(ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
                if (hasImage) ...[
                  const SizedBox(height: GymSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: onRemoveImage,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: st.danger.bg,
                        foregroundColor: st.danger.fg,
                        side: BorderSide(color: st.danger.border),
                        shape: const RoundedRectangleBorder(
                          borderRadius: GymRadius.radiusSm,
                        ),
                      ),
                      icon: Icon(
                        LucideIcons.trash2,
                        size: 18,
                        color: st.danger.fg,
                      ),
                      label: Text(
                        'حذف تصویر',
                        style: GymTypography.control.copyWith(
                          color: st.danger.fg,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: GymSpacing.sm),
              ],
            ),
          ),
        );
      },
    );
  }

  static void showRemoveImageDialog(
    BuildContext context,
    VoidCallback onConfirmRemove,
  ) {
    Navigator.pop(context);
    final t = context.tokens;

    GymDialog.show<void>(
      context: context,
      barrierDismissible: false,
      title: 'حذف تصویر پروفایل',
      message: 'آیا مطمئن هستید که می‌خواهید تصویر پروفایل را حذف کنید؟',
      icon: LucideIcons.trash2,
      accentColor: t.danger.fg,
      cancelLabel: 'انصراف',
      primaryLabel: 'حذف',
      onPrimary: () {
        Navigator.of(context, rootNavigator: true).maybePop();
        onConfirmRemove();
      },
    );
  }
}
