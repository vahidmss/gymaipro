import 'package:flutter/material.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/components/gym_empty_state.dart';
import 'package:gymaipro/design_system/components/gym_error_state.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/models/friendship_models.dart';
import 'package:gymaipro/my_club/services/friendship_service.dart';
import 'package:gymaipro/profile/widgets/profile_new_widgets.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/trainer_ranking/services/trainer_kpi_service.dart';
import 'package:gymaipro/user_profile/services/user_profile_service.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// اسکرین پروفایل مربی (عمومی)
class TrainerProfileScreen extends StatefulWidget {
  const TrainerProfileScreen({required this.userId, super.key});

  final String userId;

  @override
  State<TrainerProfileScreen> createState() => _TrainerProfileScreenState();
}

class _TrainerProfileScreenState extends State<TrainerProfileScreen> {
  Map<String, dynamic>? _profile;
  bool _loading = true;
  bool _loadFailed = false;
  TrainerKpis? _trainerKpis;
  FriendshipStatus _friendshipStatus = FriendshipStatus.none;
  bool _actionLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadFailed = false;
      });
    }
    try {
      _profile = await UserProfileService.fetchProfile(widget.userId);
      final targetId = _getTargetId();

      if (_profile != null && targetId.isNotEmpty) {
        await Future.wait([
          _loadTrainerKpis(targetId),
          _loadFriendshipStatus(),
        ]);
      }
    } catch (_) {
      _profile = null;
      _loadFailed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadFriendshipStatus() async {
    try {
      final viewerProfile = await SimpleProfileService.getCurrentProfile();
      final viewerProfileId = (viewerProfile?['id'] ?? '').toString();

      if (viewerProfileId.isNotEmpty) {
        final targetAuthId =
            _profile?['auth_user_id']?.toString() ??
            _profile?['id']?.toString() ??
            widget.userId;

        if (targetAuthId.isNotEmpty) {
          _friendshipStatus = await FriendshipService.getFriendshipStatus(
            targetAuthId,
          );
        }
      }
    } catch (_) {
      // Ignore errors
    }
  }

  String _getTargetId() {
    final profileId = (_profile?['id'] ?? '').toString();
    return profileId.isNotEmpty ? profileId : widget.userId;
  }

  Future<void> _loadTrainerKpis(String targetId) async {
    try {
      _trainerKpis = await TrainerKpiService().getTrainerKpis(targetId);
    } catch (_) {
      _trainerKpis = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: t.accent));
    }

    if (_profile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(GymSpacing.xxl),
          child: ReadingColumn(
            maxWidth: 440,
            alignment: AlignmentDirectional.center,
            child: _loadFailed
                ? GymErrorState(
                    title: 'بارگذاری پروفایل مربی انجام نشد',
                    message:
                        'در دریافت اطلاعات مربی خطایی رخ داد؛ دوباره تلاش کنید.',
                    onRetry: _load,
                  )
                : GymEmptyState(
                    icon: LucideIcons.userX,
                    title: 'پروفایل یافت نشد',
                    actionLabel: 'تلاش دوباره',
                    onAction: _load,
                  ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: GymSpacing.xxxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildGroundedHeader(t),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GymSpacing.lg,
              GymSpacing.lg,
              GymSpacing.lg,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildQuickActions(t),
                const SizedBox(height: GymSpacing.lg),
                ModernTrainerKpiDashboard(
                  profileData: _profile!,
                  kpis: _trainerKpis,
                  onOpenTrainerRanking: () =>
                      Navigator.pushNamed(context, '/trainer-ranking'),
                  isSelfView: false,
                ),
                _buildFullProfileLink(t),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullProfileLink(GymTokens t) {
    return Material(
      color: t.surface,
      borderRadius: GymRadius.radiusMd,
      child: InkWell(
        onTap: () => Navigator.pushNamed(
          context,
          '/trainer-detail',
          arguments: {
            'trainerId': (_profile?['id'] ?? widget.userId).toString(),
          },
        ),
        borderRadius: GymRadius.radiusMd,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: GymSpacing.lg,
            vertical: GymSpacing.md + 2,
          ),
          decoration: BoxDecoration(
            borderRadius: GymRadius.radiusMd,
            border: Border.all(color: t.border),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.externalLink, size: 18, color: t.inkAccent),
              const SizedBox(width: GymSpacing.md),
              Expanded(
                child: Text(
                  'مشاهده صفحه کامل مربی و برنامه‌ها',
                  style: GymTypography.bodyStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
              ),
              Icon(LucideIcons.chevronLeft, size: 18, color: t.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroundedHeader(GymTokens t) {
    final firstName = (_profile?['first_name'] ?? '').toString();
    final lastName = (_profile?['last_name'] ?? '').toString();
    final username = (_profile?['username'] ?? '').toString();
    final bio = (_profile?['bio'] ?? '').toString();
    String avatarUrl = (_profile?['avatar_url'] ?? '').toString();
    if (avatarUrl.toLowerCase() == 'null') avatarUrl = '';

    final displayName = [firstName, lastName].join(' ').trim().isNotEmpty
        ? [firstName, lastName].join(' ').trim()
        : (username.isNotEmpty ? username : 'کاربر');
    final rankingValue = (_profile?['ranking'] as num?)?.toInt();

    final metaParts = <String>[
      'مربی',
      if (rankingValue != null && rankingValue > 0)
        'رتبه ${GymNumbers.integer(rankingValue)}',
      if (username.isNotEmpty) '@$username',
    ];

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.borderSubtle)),
      ),
      padding: const EdgeInsets.fromLTRB(
        GymSpacing.lg,
        GymSpacing.xl,
        GymSpacing.lg,
        GymSpacing.xl,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () {
              if (avatarUrl.isNotEmpty) _showAvatar(avatarUrl);
            },
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.neutralFill,
                border: Border.all(color: t.border, width: 1.5),
              ),
              child: ClipOval(
                child: avatarUrl.isNotEmpty
                    ? GymaiNetworkImage(imageUrl: avatarUrl)
                    : ColoredBox(
                        color: t.neutralFill,
                        child: Icon(
                          LucideIcons.user,
                          size: 32,
                          color: t.textSecondary,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(width: GymSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        displayName,
                        style: GymTypography.heading.copyWith(
                          color: t.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (_profile?['is_verified'] == true) ...[
                      const SizedBox(width: 6),
                      Icon(LucideIcons.badgeCheck, color: t.info.fg, size: 18),
                    ],
                  ],
                ),
                const SizedBox(height: GymSpacing.xs),
                Text(
                  metaParts.join(' · '),
                  style: GymTypography.metaStrong.tabular.copyWith(
                    color: t.inkAccent,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (bio.isNotEmpty) ...[
                  const SizedBox(height: GymSpacing.xs + 2),
                  Text(
                    bio,
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAvatar(String url) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: ClipRRect(
          borderRadius: GymRadius.radiusLg,
          child: GymaiNetworkImage(imageUrl: url),
        ),
      ),
    );
  }

  Widget _buildQuickActions(GymTokens t) {
    final currentAuthId = GymBackend.instance.client.auth.currentUser?.id;
    final profileAuthId = (_profile?['auth_user_id'] ?? '').toString();
    final profileId = (_profile?['id'] ?? '').toString();
    final isSelf =
        currentAuthId != null &&
        (currentAuthId == profileAuthId || currentAuthId == profileId);

    if (isSelf) return const SizedBox.shrink();

    final firstName = (_profile?['first_name'] ?? '').toString();
    final lastName = (_profile?['last_name'] ?? '').toString();
    final username = (_profile?['username'] ?? '').toString();
    final displayName = [firstName, lastName].join(' ').trim().isNotEmpty
        ? [firstName, lastName].join(' ').trim()
        : (username.isNotEmpty ? username : 'کاربر');

    final isPrimaryAction =
        _friendshipStatus == FriendshipStatus.none ||
        _friendshipStatus == FriendshipStatus.requestReceived;

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 46,
            child: isPrimaryAction
                ? FilledButton.icon(
                    onPressed: _actionLoading ? null : _handleFriendAction,
                    style: FilledButton.styleFrom(
                      backgroundColor: t.accent,
                      foregroundColor: t.onAccent,
                      elevation: 0,
                      shape: const RoundedRectangleBorder(
                        borderRadius: GymRadius.radiusSm,
                      ),
                    ),
                    icon: _actionLoading
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: t.onAccent,
                            ),
                          )
                        : Icon(
                            _getFriendshipIcon(_friendshipStatus),
                            size: 17,
                            color: t.onAccent,
                          ),
                    label: Text(
                      FriendshipStatusHelper.getStatusText(_friendshipStatus),
                      style: GymTypography.metaStrong.copyWith(
                        color: t.onAccent,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: _actionLoading ? null : _handleFriendAction,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.textPrimary,
                      backgroundColor: t.surface,
                      side: BorderSide(color: t.border),
                      shape: const RoundedRectangleBorder(
                        borderRadius: GymRadius.radiusSm,
                      ),
                    ),
                    icon: _actionLoading
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: t.textPrimary,
                            ),
                          )
                        : Icon(
                            _getFriendshipIcon(_friendshipStatus),
                            size: 17,
                            color: t.textSecondary,
                          ),
                    label: Text(
                      FriendshipStatusHelper.getStatusText(_friendshipStatus),
                      style: GymTypography.metaStrong.copyWith(
                        color: t.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: GymSpacing.md),
        Expanded(
          child: SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              onPressed: () {
                final targetProfileId = (_profile?['id'] ?? widget.userId)
                    .toString();
                Navigator.pushNamed(
                  context,
                  '/chat',
                  arguments: {
                    'otherUserId': targetProfileId,
                    'otherUserName': displayName,
                  },
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: t.textPrimary,
                backgroundColor: t.surface,
                side: BorderSide(color: t.border),
                shape: const RoundedRectangleBorder(
                  borderRadius: GymRadius.radiusSm,
                ),
              ),
              icon: Icon(
                LucideIcons.messageCircle,
                size: 17,
                color: t.inkAccent,
              ),
              label: Text(
                'پیام',
                style: GymTypography.metaStrong.copyWith(color: t.textPrimary),
              ),
            ),
          ),
        ),
      ],
    );
  }

  IconData _getFriendshipIcon(FriendshipStatus status) {
    switch (status) {
      case FriendshipStatus.friends:
        return LucideIcons.userCheck;
      case FriendshipStatus.requestSent:
        return LucideIcons.clock;
      case FriendshipStatus.requestReceived:
        return LucideIcons.userPlus;
      default:
        return LucideIcons.userPlus;
    }
  }

  Future<void> _handleFriendAction() async {
    if (_actionLoading) return;
    setState(() => _actionLoading = true);

    try {
      final targetAuthId =
          _profile?['auth_user_id']?.toString() ??
          _profile?['id']?.toString() ??
          widget.userId;

      switch (_friendshipStatus) {
        case FriendshipStatus.none:
        case FriendshipStatus.requestRejected:
          await FriendshipService.sendFriendRequest(targetAuthId);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('درخواست دوستی ارسال شد')),
            );
            setState(() => _friendshipStatus = FriendshipStatus.requestSent);
          }
        case FriendshipStatus.requestReceived:
          final requests = await FriendshipService.getReceivedRequests();
          final request = requests.firstWhere(
            (r) => r.requesterId == targetAuthId,
          );
          await FriendshipService.acceptFriendRequest(request.id);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('درخواست دوستی پذیرفته شد')),
            );
            setState(() => _friendshipStatus = FriendshipStatus.friends);
          }
        case FriendshipStatus.friends:
          break;
        default:
          break;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              GymErrorCopy.from(
                e,
                fallback: 'انجام درخواست دوستی ممکن نشد؛ دوباره تلاش کنید.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _actionLoading = false);
    }
  }
}
