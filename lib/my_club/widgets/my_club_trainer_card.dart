import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/services/ai_trainer_service.dart';
import 'package:gymaipro/widgets/gymai_trainer_avatar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// کارت مربی در تب «مربی» باشگاه من — فشرده و کاربردی.
class MyClubTrainerCard extends StatelessWidget {
  const MyClubTrainerCard({
    required this.trainer,
    required this.onChat,
    required this.onViewProfile,
    required this.onEndRelationship,
    super.key,
  });

  final Map<String, dynamic> trainer;
  final VoidCallback? onChat;
  final VoidCallback onViewProfile;
  final VoidCallback onEndRelationship;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final profile = trainer['trainer'] as Map<String, dynamic>?;
    final status = trainer['status'] as String? ?? 'pending';
    final isActive = status == 'active';
    final trainerId =
        profile?['id'] as String? ?? trainer['trainer_id'] as String?;
    final isAi = AITrainerService.isGymaiTrainer(
      userId: trainerId,
      username: profile?['username'] as String?,
    );
    final displayName = _displayName(profile);
    final username = (profile?['username'] as String?)?.trim() ?? '';
    final rating = _formatRating(profile?['rating']);
    final experience = profile?['experience_years'];
    final specialization = _formatSpecializations(profile?['specializations']);

    final metaParts = <String>[
      if (isAi) 'مربی هوشمند',
      if (rating != null) 'امتیاز $rating',
      if (experience != null && experience.toString().isNotEmpty)
        '${GymNumbers.digits(experience.toString())} سال سابقه',
    ];

    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: GymRadius.radiusMd,
          side: BorderSide(color: isActive ? t.accentBorder : t.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onViewProfile,
          child: Padding(
            padding: EdgeInsets.all(14.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GymaiTrainerAvatar(
                      avatarUrl: profile?['avatar_url'] as String?,
                      userId: trainerId,
                      username: username,
                      size: 52,
                      fallback: Icon(
                        LucideIcons.user,
                        size: 24,
                        color: t.inkAccent,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GymTypography.bodyStrong.copyWith(
                                    color: t.textPrimary,
                                  ),
                                ),
                              ),
                              SizedBox(width: 8.w),
                              _StatusLabel(status: status),
                            ],
                          ),
                          if (username.isNotEmpty) ...[
                            SizedBox(height: 2.h),
                            Text(
                              '@$username',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GymTypography.meta.copyWith(
                                color: t.textSecondary,
                              ),
                            ),
                          ],
                          if (metaParts.isNotEmpty) ...[
                            SizedBox(height: 4.h),
                            Text(
                              metaParts.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GymTypography.meta
                                  .copyWith(color: t.textSecondary)
                                  .tabular,
                            ),
                          ],
                          if (specialization != null) ...[
                            SizedBox(height: 4.h),
                            Text(
                              specialization,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GymTypography.meta.copyWith(
                                color: t.textTertiary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _ActionButton(
                        icon: LucideIcons.messageCircle,
                        label: 'پیام',
                        filled: true,
                        enabled: isActive && onChat != null,
                        onPressed: isActive ? onChat : null,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: _ActionButton(
                        icon: LucideIcons.user,
                        label: 'پروفایل',
                        filled: false,
                        enabled: true,
                        onPressed: onViewProfile,
                      ),
                    ),
                    SizedBox(width: 4.w),
                    _MoreMenu(onEndRelationship: onEndRelationship),
                  ],
                ),
                if (!isActive) ...[
                  SizedBox(height: 8.h),
                  Text(
                    status == 'pending'
                        ? 'پس از تأیید مربی می‌توانید پیام بفرستید.'
                        : 'رابطه غیرفعال است؛ برای هماهنگی پروفایل را ببینید.',
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// نام نمایشی مربی از ردیف `trainer_clients`.
  static String displayNameFor(Map<String, dynamic> trainerRow) {
    return _displayName(trainerRow['trainer'] as Map<String, dynamic>?);
  }

  static String _displayName(Map<String, dynamic>? profile) {
    if (profile == null) return 'مربی';
    final first = (profile['first_name'] as String?)?.trim() ?? '';
    final last = (profile['last_name'] as String?)?.trim() ?? '';
    final username = (profile['username'] as String?)?.trim() ?? '';
    final full = '$first $last'.trim();
    if (full.isNotEmpty) return full;
    if (username == AITrainerService.systemUsername) {
      return AppConfig.gymAiDisplayName;
    }
    if (username.isNotEmpty) return username;
    return 'مربی';
  }

  static String? _formatRating(dynamic raw) {
    if (raw == null) return null;
    final n = raw is num ? raw.toDouble() : double.tryParse(raw.toString());
    if (n == null || n <= 0) return null;
    return GymNumbers.decimal(n, fractionDigits: 1, trimTrailingZeros: false);
  }

  static String? _formatSpecializations(dynamic raw) {
    if (raw == null) return null;
    if (raw is List) {
      final parts = raw
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (parts.isEmpty) return null;
      return parts.take(3).join(' · ');
    }
    final s = raw.toString().trim();
    return s.isEmpty ? null : s;
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (label, color) = switch (status) {
      'active' => ('فعال', t.success.fg),
      'pending' => ('در انتظار', t.warning.fg),
      'ended' => ('پایان‌یافته', t.textSecondary),
      'rejected' => ('رد شده', t.danger.fg),
      _ => ('غیرفعال', t.textSecondary),
    };

    return Text(
      label,
      style: GymTypography.metaStrong.copyWith(color: color),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.filled,
    required this.enabled,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool filled;
  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = enabled
        ? (filled ? t.onAccent : t.textPrimary)
        : t.textDisabled;
    final bg = enabled && filled
        ? t.accent
        : (enabled ? t.neutralFill : t.neutralFill);
    final borderColor = enabled
        ? (filled ? Colors.transparent : t.border)
        : t.borderSubtle;

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: GymRadius.radiusSm,
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 10.w),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: fg),
              SizedBox(width: 6.w),
              Text(
                label,
                style: GymTypography.metaStrong.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.onEndRelationship});

  final VoidCallback onEndRelationship;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return PopupMenuButton<String>(
      icon: Icon(
        LucideIcons.ellipsisVertical,
        color: t.textSecondary,
        size: 20,
      ),
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      color: t.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: GymRadius.radiusMd,
        side: BorderSide(color: t.borderSubtle),
      ),
      onSelected: (value) {
        if (value == 'end') onEndRelationship();
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          value: 'end',
          child: Row(
            children: [
              Icon(LucideIcons.userMinus, size: 18, color: t.danger.fg),
              SizedBox(width: 10.w),
              Text(
                'پایان رابطه',
                style: GymTypography.metaStrong.copyWith(color: t.danger.fg),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
