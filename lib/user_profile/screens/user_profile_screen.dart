import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_empty_state.dart';
import 'package:gymaipro/design_system/components/gym_error_state.dart';
import 'package:gymaipro/design_system/icons/gym_icons.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/my_club/services/confidential_user_info_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/services/trainer_service.dart';
import 'package:gymaipro/user_profile/screens/athlete_profile_screen.dart';
import 'package:gymaipro/user_profile/screens/trainer_profile_screen.dart';
import 'package:gymaipro/user_profile/services/user_profile_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Wrapper برای پروفایل کاربر - بر اساس role اسکرین مناسب رو نمایش می‌دهد
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({required this.userId, super.key});

  final String userId;

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  Map<String, dynamic>? _profile;
  bool _loading = true;
  bool _loadFailed = false;
  bool _hasTrainerAccess = false;
  bool _confHasConsented = false;
  Map<String, dynamic>? _confidentialData;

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
        await _checkTrainerAccess(targetId);
      }
    } catch (_) {
      _profile = null;
      _loadFailed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _getTargetId() {
    final profileId = (_profile?['id'] ?? '').toString();
    return profileId.isNotEmpty ? profileId : widget.userId;
  }

  Future<void> _checkTrainerAccess(String targetId) async {
    try {
      final viewerProfile = await SimpleProfileService.getCurrentProfile();
      final viewerProfileId = (viewerProfile?['id'] ?? '').toString();

      if (viewerProfileId.isEmpty) return;

      final trainerService = TrainerService();
      final isTrainer = await trainerService.isClientOfTrainer(
        targetId,
        viewerProfileId,
      );

      if (!isTrainer) return;

      _hasTrainerAccess = true;
      _confHasConsented =
          await ConfidentialUserInfoService.getConsentStatusForProfile(
            targetId,
          );

      if (_confHasConsented) {
        _confidentialData =
            await ConfidentialUserInfoService.loadUserDataForProfile(
              targetId,
            );
      }
    } catch (_) {
      // Silent fail - trainer access will remain false
    }
  }

  String get _userRole => (_profile?['role'] ?? 'athlete').toString();
  bool get _isTrainerProfile => _userRole == 'trainer';

  String get _appBarTitle {
    if (_isTrainerProfile) return 'پروفایل مربی';
    if (_hasTrainerAccess) return 'پروفایل شاگرد';
    return 'پروفایل کاربر';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: _buildAppBar(context, t),
        body: _buildBody(t),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, GymTokens t) {
    return AppBar(
      backgroundColor: t.surface,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: t.borderSubtle),
      ),
      leading: IconButton(
        icon: Icon(GymIcons.back, color: t.textPrimary, size: 22),
        onPressed: () => Navigator.pop(context),
        tooltip: 'بازگشت',
      ),
      title: Text(
        _appBarTitle,
        style: GymTypography.heading.copyWith(color: t.textPrimary),
      ),
    );
  }

  Widget _buildBody(GymTokens t) {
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
                        'در دریافت اطلاعات کاربر خطایی رخ داد؛ اتصال شبکه را بررسی و دوباره تلاش کنید.',
                    onRetry: _load,
                  )
                : GymEmptyState(
                    icon: LucideIcons.userX,
                    title: 'پروفایل یافت نشد',
                    message:
                        'اطلاعات این کاربر در دسترس نیست یا حساب او غیرفعال شده است.',
                    actionLabel: 'تلاش دوباره',
                    onAction: _load,
                  ),
          ),
        ),
      );
    }

    if (_isTrainerProfile) {
      return TrainerProfileScreen(userId: widget.userId);
    }

    return AthleteProfileScreen(
      userId: widget.userId,
      isTrainerViewer: _hasTrainerAccess,
      confHasConsented: _confHasConsented,
      confidentialData: _confidentialData,
    );
  }
}
