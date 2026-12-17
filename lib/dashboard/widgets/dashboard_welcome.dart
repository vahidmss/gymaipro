import 'package:flutter/material.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/dashboard/widgets/dashboard_rank_chip.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// هویت یکپارچه بالای خانه: آواتار + سلام و نام + متای فشرده جدولی.
class WelcomeCard extends StatelessWidget {
  const WelcomeCard({
    required this.username,
    required this.welcomeMessage,
    super.key,
    this.profileData,
    this.streak,
  });

  final String username;
  final String welcomeMessage;
  final Map<String, dynamic>? profileData;
  final int? streak;

  String _getDisplayName() {
    if (profileData != null) {
      final firstName = profileData!['first_name']?.toString() ?? '';
      final lastName = profileData!['last_name']?.toString() ?? '';
      final userUsername = profileData!['username']?.toString() ?? '';

      if (firstName.isNotEmpty || lastName.isNotEmpty) {
        return '$firstName $lastName'.trim();
      }
      if (userUsername.isNotEmpty) {
        return userUsername;
      }
    }
    return username.isNotEmpty ? username : 'کاربر گرامی';
  }

  String? get _avatarUrl {
    final url = profileData?['avatar_url']?.toString();
    if (url == null || url.isEmpty) return null;
    return url;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = _getDisplayName();
    final streakDays = (streak != null && streak! > 0) ? streak! : 0;
    final userId = GymBackend.instance.client.auth.currentUser?.id ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        textDirection: TextDirection.rtl,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () {
              if (userId.isNotEmpty) {
                Navigator.pushNamed(context, '/profile');
              }
            },
            child: _WelcomeAvatar(avatarUrl: _avatarUrl, name: name),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$welcomeMessage، $name',
                  style: GymTypography.heading.copyWith(color: t.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.rtl,
                ),
                const SizedBox(height: 4),
                _WelcomeMetaRow(streakDays: streakDays),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeAvatar extends StatelessWidget {
  const _WelcomeAvatar({required this.avatarUrl, required this.name});

  final String? avatarUrl;
  final String name;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final initial = name.isNotEmpty ? name.substring(0, 1) : 'ج';

    return Container(
      width: 48,
      height: 48,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: t.accentBorder, width: 1.5),
      ),
      child: ClipOval(
        child: avatarUrl != null
            ? GymaiNetworkImage(
                imageUrl: avatarUrl!,
                placeholder: _fallback(t, initial),
                errorWidget: _fallback(t, initial),
              )
            : _fallback(t, initial),
      ),
    );
  }

  Widget _fallback(GymTokens t, String initial) {
    return ColoredBox(
      color: t.accentSoft,
      child: Center(
        child: Text(
          initial,
          style: GymTypography.heading.copyWith(color: t.inkAccent),
        ),
      ),
    );
  }
}

class _WelcomeMetaRow extends StatelessWidget {
  const _WelcomeMetaRow({required this.streakDays});

  final int streakDays;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasStreak = streakDays > 0;

    return Row(
      textDirection: TextDirection.rtl,
      children: [
        if (hasStreak) ...[
          Icon(LucideIcons.flame, size: 15, color: t.inkAccent),
          const SizedBox(width: 4),
          Text(
            streakDays == 1
                ? 'روز اول'
                : '${GymNumbers.integer(streakDays)} روز پیاپی',
            style: GymTypography.meta.tabular.copyWith(color: t.textSecondary),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: SizedBox(
              height: 12,
              child: VerticalDivider(width: 1, thickness: 1, color: t.border),
            ),
          ),
        ],
        const Expanded(child: DashboardRankChip()),
      ],
    );
  }
}
