import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// دیالوگ نمایش پیشرفت آپلود (بدون انیمیشن پالس چرخه‌ای، سازگار با هر دو تم).
class UploadProgressDialog extends StatelessWidget {
  const UploadProgressDialog({
    required this.title,
    required this.progress,
    super.key,
    this.fileName,
    this.statusText,
    this.isIndeterminate = false,
  });

  final String title;
  final String? fileName;
  final double progress;
  final String? statusText;
  final bool isIndeterminate;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final progressPercent = (progress * 100).clamp(0.0, 100.0).toInt();

    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: t.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: t.accentSoft,
                    border: Border.all(color: t.accentBorder),
                  ),
                  child: Icon(
                    LucideIcons.upload,
                    color: t.inkAccent,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: GymTypography.heading.copyWith(color: t.textPrimary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                if (fileName != null) ...[
                  Text(
                    fileName!,
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 20),
                ] else
                  const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: isIndeterminate ? null : progress.clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: t.neutralFill,
                    valueColor: AlwaysStoppedAnimation<Color>(t.accent),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isIndeterminate
                          ? 'در حال آماده‌سازی...'
                          : GymNumbers.percent(progressPercent),
                      style: GymTypography.bodyStrong.copyWith(
                        color: t.inkAccent,
                      ),
                    ),
                    if (statusText != null)
                      Expanded(
                        child: Text(
                          statusText!,
                          style: GymTypography.meta.copyWith(
                            color: t.textSecondary,
                          ),
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Helper برای نمایش دیالوگ آپلود
class UploadProgressHelper {
  static OverlayEntry? _overlayEntry;
  static BuildContext? _context;
  static String _title = '';
  static String? _fileName;
  static double _progress = 0;
  static String? _statusText;
  static bool _isIndeterminate = false;

  /// نمایش دیالوگ آپلود (ایمن در برابر فراخوانی‌های تکراری و نشت Overlay)
  static void show({
    required BuildContext context,
    required String title,
    String? fileName,
    double progress = 0.0,
    String? statusText,
    bool isIndeterminate = false,
  }) {
    hide();
    if (!context.mounted) return;
    _context = context;
    _title = title;
    _fileName = fileName;
    _progress = progress;
    _statusText = statusText;
    _isIndeterminate = isIndeterminate;

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _overlayEntry = OverlayEntry(
      builder: (context) => Material(
        color: Colors.black.withValues(alpha: 0.5),
        child: Center(
          child: UploadProgressDialog(
            title: _title,
            fileName: _fileName,
            progress: _progress,
            statusText: _statusText,
            isIndeterminate: _isIndeterminate,
          ),
        ),
      ),
    );

    overlay.insert(_overlayEntry!);
  }

  /// به‌روزرسانی progress
  static void update({
    double? progress,
    String? statusText,
    String? fileName,
    bool? isIndeterminate,
  }) {
    final entry = _overlayEntry;
    final ctx = _context;
    if (entry == null || !entry.mounted || ctx == null || !ctx.mounted) return;

    if (progress != null) _progress = progress;
    if (statusText != null) _statusText = statusText;
    if (fileName != null) _fileName = fileName;
    if (isIndeterminate != null) _isIndeterminate = isIndeterminate;

    entry.markNeedsBuild();
  }

  /// بستن دیالوگ
  static void hide() {
    try {
      if (_overlayEntry?.mounted == true) {
        _overlayEntry?.remove();
      }
    } on Object catch (_) {}
    _overlayEntry = null;
    _context = null;
    _progress = 0.0;
    _statusText = null;
  }
}
