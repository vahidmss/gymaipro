import 'package:flutter/material.dart';
import 'package:gymaipro/announcements/models/in_app_announcement.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

class InAppAnnouncementModal extends StatelessWidget {
  const InAppAnnouncementModal({
    required this.announcement,
    required this.onDismiss,
    required this.onCtaTap,
    super.key,
  });

  final InAppAnnouncement announcement;
  final VoidCallback onDismiss;
  final VoidCallback onCtaTap;

  Future<bool> _openCta(BuildContext context) async {
    final value = announcement.ctaValue?.trim();
    if (value == null || value.isEmpty) return false;

    try {
      switch (announcement.ctaType) {
        case AnnouncementCtaType.deepLink:
          await Navigator.of(context).pushNamed(value);
          return true;
        case AnnouncementCtaType.externalUrl:
          final uri = Uri.tryParse(value);
          if (uri == null || uri.scheme.isEmpty) return false;
          final opened = await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          );
          return opened;
        case AnnouncementCtaType.none:
          return false;
      }
    } on Object catch (_) {
      if (context.mounted) {
        final t = context.tokens;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: t.danger.fg,
            content: Text(
              'لینک اقدام قابل باز شدن نیست',
              style: GymTypography.metaStrong.copyWith(
                color: t.isDark ? t.bgDeep : t.surface,
              ),
            ),
          ),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasMedia = announcement.mediaUrl?.trim().isNotEmpty ?? false;
    final duration = GymMotion.durationOf(
      context,
      GymMotion.emphasizedDuration,
    );
    final curve = GymMotion.curveOf(context);
    final yOffset = GymMotion.offsetOf(context, 10);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: GymSpacing.xl,
        vertical: GymSpacing.xxl,
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: duration == Duration.zero ? 1 : 0, end: 1),
        duration: duration,
        curve: curve,
        builder: (context, value, child) {
          return Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, yOffset * (1 - value)),
              child: child,
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(GymSpacing.xl),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: GymRadius.radiusLg,
            border: Border.all(color: t.border),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: t.accentSoft,
                        borderRadius: GymRadius.radiusSm,
                        border: Border.all(color: t.accentBorder),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        LucideIcons.megaphone,
                        color: t.inkAccent,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: GymSpacing.md),
                    Expanded(
                      child: Text(
                        'اطلاعیه جدید',
                        textDirection: TextDirection.rtl,
                        style: GymTypography.metaStrong.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: onDismiss,
                      tooltip: 'بستن',
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        LucideIcons.x,
                        size: 20,
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (hasMedia) ...[
                  const SizedBox(height: GymSpacing.md),
                  _buildMedia(t),
                ],
                const SizedBox(height: GymSpacing.lg),
                Text(
                  announcement.title,
                  textDirection: TextDirection.rtl,
                  style: GymTypography.heading.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: GymSpacing.sm),
                Text(
                  announcement.description,
                  textDirection: TextDirection.rtl,
                  style: GymTypography.body.copyWith(color: t.textSecondary),
                ),
                const SizedBox(height: GymSpacing.xl),
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onDismiss,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: t.textPrimary,
                          side: BorderSide(color: t.border),
                          minimumSize: const Size.fromHeight(44),
                          shape: const RoundedRectangleBorder(
                            borderRadius: GymRadius.radiusSm,
                          ),
                        ),
                        child: Text(
                          'بعدا',
                          style: GymTypography.control.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: GymSpacing.md),
                    Expanded(
                      child: FilledButton(
                        onPressed: announcement.hasCta
                            ? () async {
                                final opened = await _openCta(context);
                                if (opened) {
                                  onCtaTap();
                                }
                              }
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: t.accent,
                          foregroundColor: t.onAccent,
                          disabledBackgroundColor: t.neutralFill,
                          disabledForegroundColor: t.textDisabled,
                          minimumSize: const Size.fromHeight(44),
                          elevation: 0,
                          shape: const RoundedRectangleBorder(
                            borderRadius: GymRadius.radiusSm,
                          ),
                        ),
                        child: Text(
                          (announcement.ctaText?.trim().isNotEmpty ?? false)
                              ? announcement.ctaText!.trim()
                              : 'بزن بریم',
                          style: GymTypography.control.copyWith(
                            color: announcement.hasCta
                                ? t.onAccent
                                : t.textDisabled,
                          ),
                        ),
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

  Widget _buildMedia(GymTokens t) {
    final mediaUrl = announcement.mediaUrl?.trim();
    if (mediaUrl == null || mediaUrl.isEmpty) return const SizedBox.shrink();

    if (announcement.mediaType == AnnouncementMediaType.video) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(GymSpacing.lg),
        decoration: BoxDecoration(
          color: t.neutralFill,
          borderRadius: GymRadius.radiusMd,
          border: Border.all(color: t.borderSubtle),
        ),
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            Icon(
              LucideIcons.playCircle,
              color: t.inkAccent,
              size: 24,
            ),
            const SizedBox(width: GymSpacing.md),
            Expanded(
              child: Text(
                'ویدیو این اطلاعیه آماده مشاهده است',
                textDirection: TextDirection.rtl,
                style: GymTypography.metaStrong.copyWith(
                  color: t.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: GymRadius.radiusMd,
      child: GymaiNetworkImage(
        imageUrl: mediaUrl,
        width: double.infinity,
        height: 180,
        errorWidget: Container(
          height: 120,
          decoration: BoxDecoration(
            color: t.neutralFill,
            borderRadius: GymRadius.radiusMd,
            border: Border.all(color: t.borderSubtle),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.image, size: 18, color: t.textTertiary),
              const SizedBox(width: GymSpacing.sm),
              Text(
                'خطا در بارگذاری تصویر',
                style: GymTypography.meta.copyWith(color: t.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
