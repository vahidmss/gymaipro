import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_progress_bar.dart';
import 'package:gymaipro/design_system/icons/gym_icons.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/ranking/models/league.dart';
import 'package:gymaipro/ranking/models/ranking_score_breakdown.dart';
import 'package:gymaipro/ranking/models/user_ranking.dart';
import 'package:gymaipro/trainer_ranking/services/trainer_kpi_service.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ModernProfileHeader extends StatelessWidget {
  const ModernProfileHeader({
    required this.profileData,
    required this.onImageTap,
    required this.onEditTap,
    required this.onSettingsTap,
    super.key,
    this.onBackTap,
    this.avatarPreviewBytes,
    this.ranking,
    this.avatarUploading = false,
    this.avatarSuccess = false,
    this.avatarError,
    this.onRetryAvatar,
  });

  final Map<String, dynamic> profileData;
  final Uint8List? avatarPreviewBytes;
  final VoidCallback onImageTap;
  final VoidCallback onEditTap;
  final VoidCallback onSettingsTap;
  final VoidCallback? onBackTap;
  final UserRanking? ranking;
  final bool avatarUploading;
  final bool avatarSuccess;
  final String? avatarError;
  final VoidCallback? onRetryAvatar;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final String fullName =
        '${profileData['first_name'] ?? ''} ${profileData['last_name'] ?? ''}'
            .trim();
    final String username = (profileData['username'] ?? 'کاربر').toString();
    final String? avatarUrl = profileData['avatar_url']?.toString();
    final role = (profileData['role'] ?? 'athlete').toString();
    final isAthlete = role == 'athlete';

    final totalScore = isAthlete ? (ranking?.totalScore ?? 0) : 0;
    final league = isAthlete ? League.getLeagueByScore(totalScore) : null;

    const goldInk = Color(0xFFF5C249);
    const heroWhite = Color(0xFFF5F4EF);
    const heroMuted = Color(0xFFA4A8B0);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14171F), Color(0xFF0A0B0E)],
        ),
        border: Border(
          bottom: BorderSide(color: Color(0x4DF2B738)),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            GymSpacing.lg,
            GymSpacing.sm,
            GymSpacing.lg,
            GymSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (onBackTap != null)
                    IconButton(
                      tooltip: 'بازگشت',
                      onPressed: onBackTap,
                      icon: const Icon(GymIcons.back, color: heroWhite, size: 22),
                    ),
                  Expanded(
                    child: Text(
                      'پروفایل من',
                      style: GymTypography.heading.copyWith(color: heroWhite),
                    ),
                  ),
                  IconButton(
                    tooltip: 'ویرایش پروفایل',
                    onPressed: onEditTap,
                    icon: const Icon(
                      LucideIcons.pencil,
                      color: heroWhite,
                      size: 20,
                    ),
                  ),
                  IconButton(
                    tooltip: 'تنظیمات',
                    onPressed: onSettingsTap,
                    icon: const Icon(
                      LucideIcons.settings,
                      color: heroWhite,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: GymSpacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: avatarUploading ? null : onImageTap,
                    child: Container(
                      width: 78,
                      height: 78,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: avatarError != null && avatarError!.isNotEmpty
                              ? t.danger.fg
                              : const Color(0xCCF2B738),
                          width: 2,
                        ),
                      ),
                      child: ClipOval(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (avatarPreviewBytes != null)
                              Image.memory(
                                avatarPreviewBytes!,
                                fit: BoxFit.cover,
                              )
                            else if (avatarUrl != null && avatarUrl.isNotEmpty)
                              GymaiNetworkImage(
                                imageUrl: avatarUrl,
                                width: 88,
                                height: 88,
                                errorWidget: _buildPlaceholder(GymTokens.dark),
                              )
                            else
                              _buildPlaceholder(GymTokens.dark),
                            if (avatarUploading)
                              _buildAvatarOverlay(t, loading: true),
                            if (avatarSuccess && !avatarUploading)
                              _buildAvatarOverlay(t, success: true),
                            if (avatarError != null &&
                                avatarError!.isNotEmpty &&
                                !avatarUploading)
                              _buildAvatarOverlay(
                                t,
                                hasError: true,
                                onRetry: onRetryAvatar,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: GymSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fullName.isNotEmpty ? fullName : username,
                          style: GymTypography.heading.copyWith(
                            fontSize: 20,
                            color: heroWhite,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (fullName.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            '@$username',
                            style: GymTypography.meta.copyWith(
                              color: heroMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: GymSpacing.sm),
                        if (isAthlete)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0x24F2B738),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0x52F2B738),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  LucideIcons.trophy,
                                  size: 14,
                                  color: goldInk,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  league!.nameFa,
                                  style: GymTypography.metaStrong.copyWith(
                                    fontSize: 12,
                                    color: goldInk,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          _buildTrainerMeta(GymTokens.dark),
                      ],
                    ),
                  ),
                ],
              ),
              if (avatarUploading ||
                  avatarSuccess ||
                  (avatarError != null && avatarError!.isNotEmpty)) ...[
                const SizedBox(height: GymSpacing.md),
                _buildUploadStatusRow(t),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUploadStatusRow(GymTokens t) {
    if (avatarUploading) {
      return Text(
        'در حال ذخیره تصویر پروفایل...',
        style: GymTypography.meta.copyWith(color: t.textSecondary),
      );
    }
    if (avatarSuccess) {
      return Row(
        children: [
          Icon(LucideIcons.circleCheck, size: 16, color: t.success.fg),
          const SizedBox(width: 6),
          Text(
            'تصویر پروفایل ذخیره شد',
            style: GymTypography.metaStrong.copyWith(color: t.success.fg),
          ),
        ],
      );
    }
    return Row(
      children: [
        Icon(LucideIcons.circleAlert, size: 16, color: t.danger.fg),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            avatarError ?? 'خطا در ذخیره تصویر',
            style: GymTypography.meta.copyWith(color: t.danger.fg),
          ),
        ),
        if (onRetryAvatar != null)
          TextButton(
            onPressed: onRetryAvatar,
            style: TextButton.styleFrom(
              foregroundColor: t.inkAccent,
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: GymSpacing.sm),
            ),
            child: Text(
              'تلاش مجدد',
              style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
            ),
          ),
      ],
    );
  }

  Widget _buildTrainerMeta(GymTokens t) {
    final rating = (profileData['rating'] as num?)?.toDouble() ?? 0.0;
    final reviewCount = (profileData['review_count'] as num?)?.toInt() ?? 0;
    final rankingValue = (profileData['ranking'] as num?)?.toInt();

    final parts = <String>['مربی'];
    if (rankingValue != null && rankingValue > 0) {
      parts.add('رتبه ${GymNumbers.integer(rankingValue)}');
    }

    return Wrap(
      spacing: GymSpacing.md,
      runSpacing: GymSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.badgeCheck, size: 15, color: t.inkAccent),
            const SizedBox(width: 6),
            Text(
              parts.join(' · '),
              style: GymTypography.metaStrong.tabular.copyWith(
                color: t.inkAccent,
              ),
            ),
          ],
        ),
        if (rating > 0)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.star, size: 15, color: t.warning.fg),
              const SizedBox(width: 4),
              Text(
                reviewCount > 0
                    ? '${GymNumbers.decimal(rating, fractionDigits: 1)} (${GymNumbers.integer(reviewCount)})'
                    : GymNumbers.decimal(rating, fractionDigits: 1),
                style: GymTypography.meta.tabular.copyWith(
                  color: t.textSecondary,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildPlaceholder(GymTokens t) {
    return ColoredBox(
      color: t.neutralFill,
      child: Icon(LucideIcons.user, size: 32, color: t.textSecondary),
    );
  }

  Widget _buildAvatarOverlay(
    GymTokens t, {
    bool loading = false,
    bool success = false,
    bool hasError = false,
    VoidCallback? onRetry,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      child: InkWell(
        onTap: loading ? null : (hasError ? onRetry : null),
        customBorder: const CircleBorder(),
        child: Center(
          child: loading
              ? SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    valueColor: AlwaysStoppedAnimation<Color>(t.accent),
                  ),
                )
              : success
              ? Icon(LucideIcons.circleCheck, size: 28, color: t.success.fg)
              : Icon(LucideIcons.rotateCw, size: 24, color: t.warning.fg),
        ),
      ),
    );
  }
}

class ModernProfileActions extends StatelessWidget {
  const ModernProfileActions({
    required this.onFriendsTap,
    required this.onMessagesTap,
    required this.onRequestsTap,
    super.key,
  });

  final VoidCallback onFriendsTap;
  final VoidCallback onMessagesTap;
  final VoidCallback onRequestsTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GymSpacing.lg,
        GymSpacing.lg,
        GymSpacing.lg,
        GymSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildActionItem(
              t,
              LucideIcons.users,
              'دوستان',
              onFriendsTap,
            ),
          ),
          const SizedBox(width: GymSpacing.sm),
          Expanded(
            child: _buildActionItem(
              t,
              LucideIcons.messageCircle,
              'پیام‌ها',
              onMessagesTap,
            ),
          ),
          const SizedBox(width: GymSpacing.sm),
          Expanded(
            child: _buildActionItem(
              t,
              LucideIcons.userPlus,
              'درخواست‌ها',
              onRequestsTap,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionItem(
    GymTokens t,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return Material(
      color: t.surface,
      borderRadius: GymRadius.radiusMd,
      child: InkWell(
        onTap: onTap,
        borderRadius: GymRadius.radiusMd,
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: GymSpacing.md,
            horizontal: GymSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: GymRadius.radiusMd,
            border: Border.all(color: t.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: t.inkAccent, size: 20),
              const SizedBox(height: GymSpacing.xs + 2),
              Text(
                label,
                style: GymTypography.metaStrong.copyWith(color: t.textPrimary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ModernGamificationStats extends StatelessWidget {
  const ModernGamificationStats({
    required this.onViewLeaderboard,
    super.key,
    this.breakdown,
    this.ranking,
  });

  final RankingScoreBreakdown? breakdown;
  final UserRanking? ranking;
  final VoidCallback onViewLeaderboard;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bool isLoading = breakdown == null;

    final RankingScoreBreakdown effectiveBreakdown =
        breakdown ??
        RankingScoreBreakdown(
          totalScore: ranking?.totalScore ?? 0,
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

    final totalScore = ranking?.totalScore ?? effectiveBreakdown.totalScore;
    final league = League.getLeagueByScore(totalScore);
    final progress = league.getProgressToNextLeague(totalScore);

    final metrics = <_ProfileMetric>[
      _ProfileMetric(
        icon: LucideIcons.flame,
        value: isLoading
            ? '—'
            : GymNumbers.integer(effectiveBreakdown.currentStreak),
        label: 'ورود متوالی',
        tone: t.warning.fg,
      ),
      _ProfileMetric(
        icon: LucideIcons.calendarCheck,
        value: isLoading
            ? '—'
            : GymNumbers.integer(effectiveBreakdown.activeDays),
        label: 'روز فعال',
        tone: t.inkAccent,
      ),
      _ProfileMetric(
        icon: LucideIcons.dumbbell,
        value: isLoading
            ? '—'
            : GymNumbers.integer(effectiveBreakdown.totalWorkouts),
        label: 'جلسات تمرین',
        tone: t.info.fg,
      ),
      _ProfileMetric(
        icon: LucideIcons.utensilsCrossed,
        value: isLoading
            ? '—'
            : GymNumbers.integer(effectiveBreakdown.totalMeals),
        label: 'وعده ثبت‌شده',
        tone: t.success.fg,
      ),
      _ProfileMetric(
        icon: LucideIcons.trophy,
        value: isLoading
            ? '—'
            : GymNumbers.integer(effectiveBreakdown.longestStreak),
        label: 'رکورد ورود',
        tone: t.inkAccent,
      ),
      _ProfileMetric(
        icon: LucideIcons.star,
        value: isLoading ? '—' : GymNumbers.integer(totalScore),
        label: 'امتیاز کل',
        tone: t.warning.fg,
      ),
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(
        GymSpacing.lg,
        GymSpacing.xs,
        GymSpacing.lg,
        GymSpacing.md,
      ),
      padding: GymSpacing.card,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'عملکرد من',
                style: GymTypography.heading.copyWith(color: t.textPrimary),
              ),
              InkWell(
                onTap: onViewLeaderboard,
                borderRadius: GymRadius.radiusSm,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: GymSpacing.xs,
                    vertical: GymSpacing.xs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'رتبه‌بندی',
                        style: GymTypography.metaStrong.copyWith(
                          color: t.inkAccent,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        LucideIcons.chevronLeft,
                        size: 16,
                        color: t.inkAccent,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.lg),
          _ProfileMetricGrid(metrics: metrics),
          const SizedBox(height: GymSpacing.xl),
          Divider(height: 1, thickness: 1, color: t.borderSubtle),
          const SizedBox(height: GymSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'پیشرفت لیگ (${league.nameFa})',
                style: GymTypography.meta.copyWith(color: t.textSecondary),
              ),
              Text(
                isLoading ? '—' : GymNumbers.percent(progress, isFraction: true),
                style: GymTypography.metaStrong.tabular.copyWith(
                  color: t.inkAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.sm),
          GymProgressBar(
            value: isLoading ? 0 : progress,
            height: 6,
            color: t.accent,
            backgroundColor: t.neutralFill,
          ),
        ],
      ),
    );
  }
}

class ModernPhysicalStats extends StatelessWidget {
  const ModernPhysicalStats({required this.profileData, super.key});

  final Map<String, dynamic> profileData;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final height = double.tryParse(profileData['height']?.toString() ?? '');
    final weight =
        (profileData['latest_weight'] as num?)?.toDouble() ??
        double.tryParse(profileData['weight']?.toString() ?? '');
    final bmi = _calculateBMI(height, weight);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: GymSpacing.lg),
      padding: GymSpacing.card,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'وضعیت جسمانی',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: GymSpacing.lg),
          Row(
            children: [
              Expanded(
                child: _buildInfoCard(
                  t,
                  'قد',
                  height != null
                      ? GymNumbers.decimal(height, fractionDigits: 1)
                      : '—',
                  height != null ? 'سانتی‌متر' : '',
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Expanded(
                child: _buildInfoCard(
                  t,
                  'وزن',
                  weight != null
                      ? GymNumbers.decimal(weight, fractionDigits: 1)
                      : '—',
                  weight != null ? 'کیلوگرم' : '',
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Expanded(
                child: _buildInfoCard(t, 'شاخص BMI', bmi, ''),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _calculateBMI(double? height, double? weight) {
    if (height != null && weight != null && height > 0) {
      final bmi = weight / ((height / 100) * (height / 100));
      return GymNumbers.decimal(bmi, fractionDigits: 1);
    }
    return '—';
  }

  Widget _buildInfoCard(
    GymTokens t,
    String title,
    String value,
    String unit,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: GymSpacing.md,
        horizontal: GymSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: t.neutralFill,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: GymTypography.meta.copyWith(color: t.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: GymSpacing.xs),
          Text(
            value,
            style: GymTypography.heading.tabular.copyWith(color: t.textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (unit.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              unit,
              style: GymTypography.meta.copyWith(color: t.textTertiary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

/// داشبورد KPI برای نقش مربی.
class ModernTrainerKpiDashboard extends StatelessWidget {
  const ModernTrainerKpiDashboard({
    required this.profileData,
    required this.kpis,
    this.onOpenTrainerRanking,
    this.onOpenTrainerDashboard,
    this.isSelfView = true,
    super.key,
  });

  final Map<String, dynamic> profileData;
  final TrainerKpis? kpis;
  final VoidCallback? onOpenTrainerRanking;
  final VoidCallback? onOpenTrainerDashboard;
  final bool isSelfView;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final role = (profileData['role'] ?? 'athlete').toString();
    if (role != 'trainer') return const SizedBox.shrink();

    final experienceYears =
        (profileData['experience_years'] as num?)?.toInt() ?? 0;
    final certificates =
        (profileData['certificates'] as List<dynamic>?)?.cast<String>() ??
        <String>[];

    final firstName = (profileData['first_name'] ?? '').toString();
    final lastName = (profileData['last_name'] ?? '').toString();
    final fullName = '$firstName $lastName'.trim();
    final titleText = isSelfView
        ? 'عملکرد من'
        : (fullName.isNotEmpty ? 'عملکرد $fullName' : 'عملکرد مربی');

    final metrics = <_ProfileMetric>[
      _ProfileMetric(
        icon: LucideIcons.users,
        value: kpis == null ? '—' : GymNumbers.integer(kpis!.totalStudents),
        label: 'کل شاگردان',
        tone: t.success.fg,
      ),
      _ProfileMetric(
        icon: LucideIcons.userCheck,
        value: kpis == null ? '—' : GymNumbers.integer(kpis!.activeStudents),
        label: 'شاگرد فعال',
        tone: t.inkAccent,
      ),
      _ProfileMetric(
        icon: LucideIcons.clipboardList,
        value: kpis == null
            ? '—'
            : GymNumbers.integer(kpis!.totalWorkoutPrograms),
        label: 'کل برنامه‌ها',
        tone: t.info.fg,
      ),
      _ProfileMetric(
        icon: LucideIcons.dumbbell,
        value: kpis == null
            ? '—'
            : GymNumbers.integer(kpis!.activeWorkoutPrograms),
        label: 'برنامه فعال',
        tone: t.info.fg,
      ),
      _ProfileMetric(
        icon: LucideIcons.music,
        value: kpis == null ? '—' : GymNumbers.integer(kpis!.totalCustomMusics),
        label: 'موزیک‌ها',
        tone: t.inkAccent,
      ),
      _ProfileMetric(
        icon: LucideIcons.thumbsUp,
        value: kpis == null
            ? '—'
            : GymNumbers.percent(kpis!.satisfactionPercent),
        label: 'رضایت',
        tone: t.warning.fg,
      ),
      if (experienceYears > 0)
        _ProfileMetric(
          icon: LucideIcons.calendar,
          value: GymNumbers.integer(experienceYears),
          label: 'سال تجربه',
          tone: t.inkAccent,
        ),
      if (certificates.isNotEmpty)
        _ProfileMetric(
          icon: LucideIcons.award,
          value: GymNumbers.integer(certificates.length),
          label: 'گواهینامه',
          tone: t.warning.fg,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: GymSpacing.md),
          padding: GymSpacing.card,
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: GymRadius.radiusMd,
            border: Border.all(color: t.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      titleText,
                      style: GymTypography.heading.copyWith(
                        color: t.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onOpenTrainerRanking != null)
                    InkWell(
                      onTap: onOpenTrainerRanking,
                      borderRadius: GymRadius.radiusSm,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: GymSpacing.xs,
                          vertical: GymSpacing.xs,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'رنکینگ مربیان',
                              style: GymTypography.metaStrong.copyWith(
                                color: t.inkAccent,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              LucideIcons.chevronLeft,
                              size: 16,
                              color: t.inkAccent,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: GymSpacing.lg),
              _ProfileMetricGrid(metrics: metrics),
            ],
          ),
        ),
        if (onOpenTrainerDashboard != null)
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: onOpenTrainerDashboard,
              icon: Icon(
                LucideIcons.layoutDashboard,
                size: 18,
                color: t.inkAccent,
              ),
              label: Text(
                'رفتن به میز کار مربی',
                style: GymTypography.control.copyWith(color: t.inkAccent),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: t.inkAccent,
                side: BorderSide(color: t.accentBorder),
                backgroundColor: t.accentSoft,
                shape: const RoundedRectangleBorder(
                  borderRadius: GymRadius.radiusSm,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ProfileMetric {
  const _ProfileMetric({
    required this.icon,
    required this.value,
    required this.label,
    required this.tone,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color tone;
}

class _ProfileMetricGrid extends StatelessWidget {
  const _ProfileMetricGrid({required this.metrics});

  final List<_ProfileMetric> metrics;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 340 ? 3 : 2;
        const gap = GymSpacing.sm;
        final itemWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: metrics.map((m) {
            return SizedBox(
              width: itemWidth,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: GymSpacing.sm,
                  vertical: GymSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: t.neutralFill,
                  borderRadius: GymRadius.radiusSm,
                  border: Border.all(color: t.borderSubtle),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(m.icon, color: m.tone, size: 18),
                    const SizedBox(height: GymSpacing.xs + 2),
                    Text(
                      m.value,
                      style: GymTypography.bodyStrong.tabular.copyWith(
                        color: t.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      m.label,
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
