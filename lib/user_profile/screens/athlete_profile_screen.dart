import 'package:flutter/material.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/components/gym_empty_state.dart';
import 'package:gymaipro/design_system/components/gym_error_state.dart';
import 'package:gymaipro/design_system/components/gym_progress_bar.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/models/friendship_models.dart';
import 'package:gymaipro/my_club/services/friendship_service.dart';
import 'package:gymaipro/ranking/models/league.dart';
import 'package:gymaipro/ranking/models/ranking_score_breakdown.dart';
import 'package:gymaipro/ranking/models/user_ranking.dart';
import 'package:gymaipro/ranking/services/ranking_score_service.dart';
import 'package:gymaipro/ranking/services/ranking_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/user_profile/services/user_profile_service.dart';
import 'package:gymaipro/user_profile/widgets/progress_metrics_widget.dart';
import 'package:gymaipro/user_profile/widgets/streak_calendar_widget.dart';
import 'package:gymaipro/user_profile/widgets/trainer_student_sections.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// اسکرین پروفایل ورزشکار (عمومی)
/// اگر [isTrainerViewer] باشد، همان صفحه با سلسله‌مراتب و اکشن‌های مربی نمایش داده می‌شود.
class AthleteProfileScreen extends StatefulWidget {
  const AthleteProfileScreen({
    required this.userId,
    this.isTrainerViewer = false,
    this.confHasConsented = false,
    this.confidentialData,
    super.key,
  });

  final String userId;
  final bool isTrainerViewer;
  final bool confHasConsented;
  final Map<String, dynamic>? confidentialData;

  @override
  State<AthleteProfileScreen> createState() => _AthleteProfileScreenState();
}

class _AthleteProfileScreenState extends State<AthleteProfileScreen> {
  Map<String, dynamic>? _profile;
  Map<String, int> _userStats = {};
  bool _loading = true;
  bool _loadFailed = false;
  UserRanking? _userRanking;
  RankingScoreBreakdown? _scoreBreakdown;
  FriendshipStatus _friendshipStatus = FriendshipStatus.none;
  bool _actionLoading = false;
  List<DateTime> _streakDates = [];

  bool get _isCoachView => widget.isTrainerViewer;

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
      final profileId = (_profile?['id'] ?? '').toString();
      final targetId = profileId.isNotEmpty ? profileId : widget.userId;

      if (_profile != null && targetId.isNotEmpty) {
        _userStats = await UserProfileService.getUserStats(targetId);

        try {
          final rankingService = RankingService();
          final scoreService = RankingScoreService();

          final ranking = await rankingService.getUserRanking(targetId);
          final breakdown = await scoreService.getScoreBreakdown(targetId);
          _userRanking = ranking;
          _scoreBreakdown = breakdown;

          final currentStreak = breakdown?.currentStreak ?? 0;
          if (currentStreak > 0) {
            final lastLoginDateStr = _profile?['last_login_date'] as String?;
            DateTime? lastLoginDate;
            if (lastLoginDateStr != null && lastLoginDateStr.isNotEmpty) {
              try {
                final parsed = DateTime.parse(lastLoginDateStr);
                lastLoginDate = DateTime(parsed.year, parsed.month, parsed.day);
              } catch (_) {}
            }
            if (lastLoginDate == null) {
              final now = DateTime.now();
              lastLoginDate = DateTime(now.year, now.month, now.day);
            }
            _streakDates = _calculateStreakDates(lastLoginDate, currentStreak);
          } else {
            _streakDates = [];
          }
        } catch (_) {}

        final viewerProfile = await SimpleProfileService.getCurrentProfile();
        final viewerProfileId = (viewerProfile?['id'] ?? '').toString();

        if (viewerProfileId.isNotEmpty) {
          final targetAuthId =
              _profile?['auth_user_id']?.toString() ??
              _profile?['id']?.toString() ??
              widget.userId;

          if (targetAuthId.isNotEmpty) {
            try {
              _friendshipStatus = await FriendshipService.getFriendshipStatus(
                targetAuthId,
              );
            } catch (_) {}
          }
        }
      }
    } catch (_) {
      _profile = null;
      _loadFailed = true;
    }
    if (mounted) setState(() => _loading = false);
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

  String get _displayName {
    final firstName = (_profile?['first_name'] ?? '').toString();
    final lastName = (_profile?['last_name'] ?? '').toString();
    final username = (_profile?['username'] ?? '').toString();
    final joined = [firstName, lastName].join(' ').trim();
    if (joined.isNotEmpty) return joined;
    if (username.isNotEmpty) return username;
    return 'کاربر';
  }

  RankingScoreBreakdown get _breakdown {
    return _scoreBreakdown ??
        RankingScoreBreakdown(
          totalScore: _userRanking?.totalScore ?? 0,
          dailyActivitiesScore: 0,
          currentStreak: 0,
          currentStreakScore: 0,
          longestStreak: 0,
          longestStreakScore: 0,
          activeDays: 0,
          activeDaysScore: 0,
          totalWorkouts: 0,
          totalWorkoutsScore: 0,
          totalMeals: 0,
          totalMealsScore: 0,
        );
  }

  void _openChat() {
    final targetProfileId = (_profile?['id'] ?? widget.userId).toString();
    Navigator.pushNamed(
      context,
      '/chat',
      arguments: {
        'otherUserId': targetProfileId,
        'otherUserName': _displayName,
      },
    );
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
                    title: 'بارگذاری پروفایل انجام نشد',
                    message:
                        'در دریافت اطلاعات کاربر خطایی رخ داد؛ دوباره تلاش کنید.',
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
                if (_isCoachView) ...[
                  _buildQuickActions(t),
                  const SizedBox(height: GymSpacing.lg),
                  TrainerStudentOverviewCard(
                    activePrograms: _userStats['active_programs'] ?? 0,
                    totalWorkouts: _breakdown.totalWorkouts,
                    totalMeals: _breakdown.totalMeals,
                    currentStreak: _breakdown.currentStreak,
                    height: _formatBodyMetric(_profile?['height'], 'سانتی‌متر'),
                    weight: _formatBodyMetric(_profile?['weight'], 'کیلوگرم'),
                    fitnessGoals: _formatFitnessGoals(
                      _profile?['fitness_goals'],
                    ),
                    lastLoginLabel: _formatLastLogin(
                      _profile?['last_login_date'],
                    ),
                  ),
                  const SizedBox(height: GymSpacing.lg),
                  TrainerConfidentialSection(
                    hasConsented: widget.confHasConsented,
                    confidentialData: widget.confidentialData,
                  ),
                  const SizedBox(height: GymSpacing.xl),
                  _buildGamificationStats(
                    t,
                    title: 'عملکرد شاگرد',
                    subtitle: 'تمرین، استریک و فعالیت‌های ثبت‌شده',
                  ),
                ] else ...[
                  _buildQuickActions(t),
                  const SizedBox(height: GymSpacing.lg),
                  _buildSocialStats(t),
                  const SizedBox(height: GymSpacing.xl),
                  _buildGamificationStats(t),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _formatBodyMetric(dynamic raw, String unit) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return null;
    final number = num.tryParse(text);
    if (number != null) {
      final pretty = number % 1 == 0
          ? GymNumbers.integer(number)
          : GymNumbers.decimal(number, fractionDigits: 1);
      return '$pretty $unit';
    }
    return '${GymNumbers.digits(text)} $unit';
  }

  String? _formatFitnessGoals(dynamic raw) {
    if (raw == null) return null;
    if (raw is List) {
      final joined = raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .join('، ');
      return joined.isEmpty ? null : joined;
    }
    final text = raw.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return null;
    return text;
  }

  String? _formatLastLogin(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return null;

    try {
      final parsed = DateTime.parse(text);
      final loginDate = DateTime(parsed.year, parsed.month, parsed.day);
      final today = DateTime.now();
      final todayDate = DateTime(today.year, today.month, today.day);
      final diff = todayDate.difference(loginDate).inDays;

      if (diff <= 0) return 'امروز';
      if (diff == 1) return 'دیروز';
      return '${GymNumbers.integer(diff)} روز پیش';
    } catch (_) {
      return null;
    }
  }

  Widget _buildGroundedHeader(GymTokens t) {
    final username = (_profile?['username'] ?? '').toString();
    final bio = (_profile?['bio'] ?? '').toString();
    String avatarUrl = (_profile?['avatar_url'] ?? '').toString();
    if (avatarUrl.toLowerCase() == 'null') avatarUrl = '';

    final totalScore =
        _userRanking?.totalScore ?? _scoreBreakdown?.totalScore ?? 0;
    final league = League.getLeagueByScore(totalScore);
    final progressToNext = league.getProgressToNextLeague(totalScore);
    final nextLeague = league.nextLeague;
    final pointsToNext = nextLeague == null
        ? 0
        : (nextLeague.minScore - totalScore).clamp(0, nextLeague.minScore);
    final progressValue = nextLeague == null
        ? 1.0
        : progressToNext.clamp(0.0, 1.0);

    final metaParts = <String>[
      if (_isCoachView) 'شاگرد شما',
      league.nameFa,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
                            _displayName,
                            style: GymTypography.heading.copyWith(
                              color: t.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_profile?['is_verified'] == true) ...[
                          const SizedBox(width: 6),
                          Icon(
                            LucideIcons.badgeCheck,
                            color: t.info.fg,
                            size: 18,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: GymSpacing.xs),
                    Text(
                      metaParts.join(' · '),
                      style: GymTypography.metaStrong.copyWith(
                        color: _isCoachView ? t.inkAccent : t.textSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (bio.isNotEmpty && !_isCoachView) ...[
                      const SizedBox(height: GymSpacing.xs + 2),
                      Text(
                        bio,
                        style: GymTypography.meta.copyWith(
                          color: t.textSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.lg),
          Divider(height: 1, thickness: 1, color: t.borderSubtle),
          const SizedBox(height: GymSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  nextLeague == null
                      ? 'بالاترین لیگ (${league.nameFa})'
                      : 'پیشرفت تا ${nextLeague.nameFa}',
                  style: GymTypography.metaStrong.copyWith(
                    color: t.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Text(
                GymNumbers.percent(progressValue, isFraction: true),
                style: GymTypography.metaStrong.tabular.copyWith(
                  color: t.inkAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.sm),
          GymProgressBar(
            value: progressValue,
            height: 6,
            color: t.accent,
            backgroundColor: t.neutralFill,
          ),
          const SizedBox(height: GymSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'امتیاز: ${GymNumbers.integer(totalScore)}',
                style: GymTypography.meta.tabular.copyWith(
                  color: t.textSecondary,
                ),
              ),
              Text(
                nextLeague == null
                    ? 'در اوج جدول'
                    : 'مانده: ${GymNumbers.integer(pointsToNext)} امتیاز',
                style: GymTypography.meta.tabular.copyWith(
                  color: t.textSecondary,
                ),
              ),
            ],
          ),
        ],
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

    if (_isCoachView) {
      return SizedBox(
        width: double.infinity,
        height: 46,
        child: FilledButton.icon(
          onPressed: _openChat,
          style: FilledButton.styleFrom(
            backgroundColor: t.accent,
            foregroundColor: t.onAccent,
            elevation: 0,
            shape: const RoundedRectangleBorder(
              borderRadius: GymRadius.radiusSm,
            ),
          ),
          icon: Icon(LucideIcons.messageCircle, size: 18, color: t.onAccent),
          label: Text(
            'پیام به شاگرد',
            style: GymTypography.control.copyWith(color: t.onAccent),
          ),
        ),
      );
    }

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
              onPressed: _openChat,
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

  Widget _buildGamificationStats(
    GymTokens t, {
    String? title,
    String? subtitle,
  }) {
    final bd = _breakdown;
    final totalScore = _userRanking?.totalScore ?? bd.totalScore;

    final bool hasAnyScore =
        bd.totalScore > 0 ||
        bd.dailyActivitiesScore > 0 ||
        bd.currentStreak > 0 ||
        bd.longestStreak > 0 ||
        bd.activeDays > 0 ||
        bd.totalWorkouts > 0 ||
        bd.totalMeals > 0 ||
        bd.articlesReadCount > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: GymSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title ?? 'عملکرد و امتیازات',
                style: GymTypography.heading.copyWith(color: t.textPrimary),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
              ],
            ],
          ),
        ),
        Container(
          padding: GymSpacing.card,
          margin: const EdgeInsets.only(bottom: GymSpacing.lg),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: GymRadius.radiusMd,
            border: Border.all(color: t.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: GymRadius.radiusSm,
                  border: Border.all(color: t.accentBorder),
                ),
                child: Icon(LucideIcons.crown, size: 22, color: t.inkAccent),
              ),
              const SizedBox(width: GymSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'امتیاز کل',
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      GymNumbers.integer(totalScore),
                      style: GymTypography.metric.copyWith(
                        fontSize: 24,
                        color: t.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.trendingUp, size: 20, color: t.success.fg),
            ],
          ),
        ),
        StreakCalendarWidget(
          streakDates: _streakDates,
          currentStreak: bd.currentStreak,
          longestStreak: bd.longestStreak,
        ),
        const SizedBox(height: GymSpacing.md),
        ProgressMetricsWidget(breakdown: bd),
        if (!hasAnyScore) ...[
          const SizedBox(height: GymSpacing.md),
          Text(
            _isCoachView
                ? 'هنوز فعالیت ثبت‌شده‌ای برای این شاگرد دیده نمی‌شود. بعد از تمرین و ثبت تغذیه، اینجا تکمیل می‌شود.'
                : 'هنوز امتیازی برای این کاربر ثبت نشده است. با فعالیت روزانه، ثبت تمرین و تغذیه، این بخش به‌تدریج تکمیل می‌شود.',
            style: GymTypography.meta.copyWith(color: t.textSecondary),
          ),
        ],
      ],
    );
  }

  List<DateTime> _calculateStreakDates(DateTime lastLoginDate, int streakDays) {
    final dates = <DateTime>[];
    if (streakDays <= 0) return dates;

    final baseDate = DateTime(
      lastLoginDate.year,
      lastLoginDate.month,
      lastLoginDate.day,
    );

    for (int i = streakDays - 1; i >= 0; i--) {
      final date = baseDate.subtract(Duration(days: i));
      dates.add(date);
    }

    return dates;
  }

  Widget _buildSocialStats(GymTokens t) {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: GymSpacing.lg,
        horizontal: GymSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          _buildSocialItem(
            t,
            'دوستان',
            GymNumbers.integer(_userStats['friends'] ?? 0),
            LucideIcons.users,
            t.info.fg,
          ),
          Container(width: 1, height: 40, color: t.borderSubtle),
          _buildSocialItem(
            t,
            'برنامه‌ها',
            GymNumbers.integer(_userStats['active_programs'] ?? 0),
            LucideIcons.clipboardList,
            t.success.fg,
          ),
          Container(width: 1, height: 40, color: t.borderSubtle),
          _buildSocialItem(
            t,
            'مربیان',
            GymNumbers.integer(_userStats['active_trainers'] ?? 0),
            LucideIcons.userCheck,
            t.inkAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildSocialItem(
    GymTokens t,
    String label,
    String value,
    IconData icon,
    Color tone,
  ) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 18, color: tone),
          const SizedBox(height: GymSpacing.xs + 2),
          Text(
            value,
            style: GymTypography.heading.tabular.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GymTypography.meta.copyWith(color: t.textSecondary),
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
}
