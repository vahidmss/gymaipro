import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/achievements/services/achievement_service.dart';
import 'package:gymaipro/auth/services/auth_service.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/dashboard/services/dashboard_cache_service.dart';
import 'package:gymaipro/dashboard/widgets/weight_chart.dart';
import 'package:gymaipro/design_system/components/gym_error_state.dart';
import 'package:gymaipro/design_system/icons/gym_icons.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/profile/models/picked_profile_image.dart';
import 'package:gymaipro/profile/widgets/profile_birth_date_widget.dart';
import 'package:gymaipro/profile/widgets/profile_form_widgets.dart';
import 'package:gymaipro/profile/widgets/profile_image_widgets.dart';
import 'package:gymaipro/profile/widgets/profile_new_widgets.dart';
import 'package:gymaipro/profile/widgets/profile_weight_controls_widget.dart';
import 'package:gymaipro/profile/widgets/weight_widgets.dart';
import 'package:gymaipro/ranking/models/ranking_score_breakdown.dart';
import 'package:gymaipro/ranking/models/user_ranking.dart';
import 'package:gymaipro/ranking/services/ranking_score_service.dart';
import 'package:gymaipro/ranking/services/ranking_service.dart';
import 'package:gymaipro/services/avatar_refresh_notifier.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/services/weekly_weight_service.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_dashboard_screen.dart';
import 'package:gymaipro/trainer_ranking/services/trainer_kpi_service.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// وضعیت آپلود تصویر پروفایل برای UX حرفه‌ای
enum AvatarUploadStatus { idle, uploading, success, error }

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  PickedProfileImage? _avatarPicked;
  bool _isLoading = false;
  bool _loadFailed = false;
  bool _isEditing = false;
  AvatarUploadStatus _avatarUploadStatus = AvatarUploadStatus.idle;
  String? _avatarUploadError;

  final Map<String, dynamic> _profileData = {};
  final Map<String, dynamic> _originalData = {};
  Timer? _autoSaveDebounce;
  UserRanking? _userRanking;
  RankingScoreBreakdown? _scoreBreakdown;
  TrainerKpis? _trainerKpis;
  int _weightChartEpoch = 0;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  @override
  void dispose() {
    _autoSaveDebounce?.cancel();
    super.dispose();
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    final t = context.tokens;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GymTypography.meta.copyWith(
            color: isError ? t.danger.fg : t.textPrimary,
          ),
        ),
        backgroundColor: isError ? t.danger.bg : t.surfaceElevated,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: GymRadius.radiusSm,
          side: BorderSide(color: isError ? t.danger.border : t.border),
        ),
      ),
    );
  }

  Future<void> _loadProfileData() async {
    SafeSetState.call(this, () {
      _isLoading = true;
    });

    try {
      await SimpleProfileService.testCurrentUser();
      final profileData = await SimpleProfileService.getCurrentProfile();

      if (profileData != null) {
        if (!mounted) return;
        SafeSetState.call(this, () {
          _loadFailed = false;
          _profileData.clear();
          _originalData.clear();
          _profileData.addAll(profileData);
          _originalData.addAll(profileData);
        });

        final avatarUrl = profileData['avatar_url'];
        if (avatarUrl != null &&
            avatarUrl is String &&
            avatarUrl.isNotEmpty &&
            mounted) {
          try {
            final achievementService = Provider.of<AchievementService>(
              context,
              listen: false,
            );
            await achievementService.updateProgress('profile_complete', 100);
          } catch (_) {}
        }

        final userId = profileData['id'];
        if (userId != null) {
          final latestWeight = await WeeklyWeightService.getLatestWeight(
            userId as String,
          );
          if (mounted && latestWeight != null) {
            SafeSetState.call(this, () {
              _profileData['latest_weight'] = latestWeight;
            });
          }
        }

        final role = (profileData['role'] ?? 'athlete').toString();
        if (role == 'athlete' && userId != null) {
          final profileId = userId as String;
          try {
            final rankingService = RankingService();
            final scoreService = RankingScoreService();

            final ranking = await rankingService.getUserRanking(profileId);
            final breakdown = await scoreService.getScoreBreakdown(profileId);
            if (mounted) {
              SafeSetState.call(this, () {
                _userRanking = ranking;
                _scoreBreakdown = breakdown;
                _trainerKpis = null;
              });
            }
            unawaited(
              scoreService.updateUserScore(profileId).then((_) async {
                if (!mounted) return;
                final refreshed = await rankingService.getUserRanking(
                  profileId,
                );
                if (!mounted || refreshed == null) return;
                SafeSetState.call(this, () {
                  _userRanking = refreshed;
                });
              }),
            );
          } catch (_) {}
        } else if (role == 'trainer' && userId != null) {
          final trainerId = userId as String;
          try {
            final kpis = await TrainerKpiService().getTrainerKpis(trainerId);
            if (mounted) {
              SafeSetState.call(this, () {
                _trainerKpis = kpis;
                _userRanking = null;
                _scoreBreakdown = null;
              });
            }
          } catch (_) {}
        }
      } else {
        SafeSetState.call(this, () {
          _loadFailed = true;
        });
      }
    } catch (e) {
      debugPrint('خطا در بارگذاری پروفایل: $e');
      SafeSetState.call(this, () {
        _loadFailed = true;
      });
    } finally {
      if (!mounted) return;
      SafeSetState.call(this, () {
        _isLoading = false;
      });
    }
  }

  void _pickImage() {
    final hasImage =
        _avatarPicked != null ||
        (_profileData.containsKey('avatar_url') &&
            _profileData['avatar_url'] != null &&
            _profileData['avatar_url'] is String &&
            (_profileData['avatar_url'] as String).isNotEmpty);

    ProfileImageWidgets.showImagePickerBottomSheet(
      context,
      _pickImageFromSource,
      _removeImage,
      hasImage,
    );
  }

  Future<void> _pickImageFromSource(ImageSource source) async {
    ProfileImageWidgets.pickImageFromSource(source, context, (picked) async {
      if (!mounted) return;
      SafeSetState.call(this, () {
        _avatarPicked = picked;
        _avatarUploadStatus = AvatarUploadStatus.uploading;
        _avatarUploadError = null;
      });

      try {
        final avatarSaved = await _saveProfileData(context);
        if (!mounted) return;
        if (avatarSaved) {
          SafeSetState.call(this, () {
            _avatarUploadStatus = AvatarUploadStatus.success;
            _avatarUploadError = null;
          });
          AvatarRefreshNotifier.instance.notifyAvatarUpdated();
          await Future<void>.delayed(const Duration(milliseconds: 1800));
          if (!mounted) return;
          SafeSetState.call(this, () {
            _avatarPicked = null;
            _avatarUploadStatus = AvatarUploadStatus.idle;
          });
        } else {
          SafeSetState.call(this, () {
            _avatarUploadStatus = AvatarUploadStatus.error;
            _avatarUploadError =
                'ذخیره تصویر انجام نشد؛ اتصال اینترنت را بررسی کنید.';
          });
        }
      } catch (e) {
        if (!mounted) return;
        SafeSetState.call(this, () {
          _avatarUploadStatus = AvatarUploadStatus.error;
          _avatarUploadError = GymErrorCopy.from(
            e,
            fallback: 'بارگذاری تصویر انجام نشد؛ دوباره تلاش کنید.',
          );
        });
      }
    });
  }

  Future<void> _retryAvatarUpload() async {
    if (_avatarPicked == null) return;
    SafeSetState.call(this, () {
      _avatarUploadStatus = AvatarUploadStatus.uploading;
      _avatarUploadError = null;
    });
    try {
      final avatarSaved = await _saveProfileData(context);
      if (!mounted) return;
      if (avatarSaved) {
        SafeSetState.call(this, () {
          _avatarUploadStatus = AvatarUploadStatus.success;
          _avatarUploadError = null;
        });
        AvatarRefreshNotifier.instance.notifyAvatarUpdated();
        await Future<void>.delayed(const Duration(milliseconds: 1800));
        if (!mounted) return;
        SafeSetState.call(this, () {
          _avatarPicked = null;
          _avatarUploadStatus = AvatarUploadStatus.idle;
        });
      } else {
        SafeSetState.call(this, () {
          _avatarUploadStatus = AvatarUploadStatus.error;
          _avatarUploadError =
              'ذخیره تصویر انجام نشد؛ اتصال اینترنت را بررسی کنید.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      SafeSetState.call(this, () {
        _avatarUploadStatus = AvatarUploadStatus.error;
        _avatarUploadError = GymErrorCopy.from(
          e,
          fallback: 'بارگذاری تصویر انجام نشد؛ دوباره تلاش کنید.',
        );
      });
    }
  }

  void _removeImage() {
    ProfileImageWidgets.showRemoveImageDialog(context, () async {
      SafeSetState.call(this, () {
        _avatarPicked = null;
        _profileData['avatar_url'] = null;
        _originalData['avatar_url'] = null;
      });

      try {
        await _saveProfileData(context);
        if (!mounted) return;
        AvatarRefreshNotifier.instance.notifyAvatarUpdated();
        _showSnackBar('تصویر پروفایل حذف شد');
      } catch (e) {
        if (!mounted) return;
        _showSnackBar(
          GymErrorCopy.from(
            e,
            fallback: 'حذف تصویر پروفایل انجام نشد؛ دوباره تلاش کنید.',
          ),
          isError: true,
        );
      }
    });
  }

  void _showWeightGuidanceDialog() {
    WeightWidgets.showWeightGuidanceDialog(context, _addWeightRecord);
  }

  Future<void> _showWeightHistoryDialog() async {
    try {
      final profileData = await SimpleProfileService.getCurrentProfile();
      if (profileData == null) return;

      final userId = profileData['id'];
      if (userId == null) return;

      final weightHistory = await WeeklyWeightService.getFullWeightHistory(
        userId as String,
      );
      if (!mounted) return;
      WeightWidgets.showWeightHistoryDialog(context, weightHistory);
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        GymErrorCopy.from(
          e,
          fallback: 'بارگذاری تاریخچه وزن انجام نشد؛ دوباره تلاش کنید.',
        ),
        isError: true,
      );
    }
  }

  Future<void> _addWeightRecord(String weightStr) async {
    try {
      final weight = WeeklyWeightService.parseWeightInput(weightStr);
      if (weight == null) {
        if (!mounted) return;
        _showSnackBar(
          'وزن واردشده معتبر نیست (مثلاً ۷۵٫۵)',
          isError: true,
        );
        return;
      }

      final userId =
          (_profileData['id'] ??
                  SimpleProfileService.peekCachedProfile()?['id'] ??
                  '')
              .toString();

      final result = await WeeklyWeightService.recordWeeklyWeightDetailed(
        userId,
        weight,
      ).timeout(const Duration(seconds: 12));

      if (!mounted) return;
      if (result.success) {
        DashboardCacheService().invalidateDashboard();
        SafeSetState.call(this, () {
          _profileData['weight'] = weight;
          _profileData['latest_weight'] = weight;
          _weightChartEpoch++;
        });
        _showSnackBar('وزن با موفقیت ثبت شد');
      } else {
        _showSnackBar(
          result.message ?? 'ثبت وزن انجام نشد؛ دوباره تلاش کنید.',
          isError: true,
        );
      }
    } on TimeoutException {
      debugPrint('Timeout در _addWeightRecord');
      if (!mounted) return;
      _showSnackBar(GymErrorCopy.timeoutError, isError: true);
    } catch (e) {
      debugPrint('خطا در _addWeightRecord: $e');
      if (!mounted) return;
      _showSnackBar(
        GymErrorCopy.from(e, fallback: 'خطا در ثبت وزن؛ دوباره تلاش کنید.'),
        isError: true,
      );
    }
  }

  /// Returns true if a new avatar was successfully uploaded and saved.
  Future<bool> _saveProfileData([BuildContext? context]) async {
    try {
      final profileData = await SimpleProfileService.getCurrentProfile();
      if (profileData == null) return false;
      final userId = profileData['id'];
      if (userId == null) return false;

      bool avatarSaved = false;
      if (_avatarPicked != null) {
        final authService = AuthService();
        final picked = _avatarPicked!;
        final imageUrl = await authService.uploadProfileImageBytes(
          userId as String,
          picked.bytes,
          extension: picked.fileName.split('.').last,
          mimeType: picked.mimeType,
        );
        if (imageUrl != null && imageUrl.isNotEmpty) {
          _profileData['avatar_url'] = imageUrl;
          avatarSaved = true;
          if (context != null && context.mounted) {
            try {
              final achievementService = Provider.of<AchievementService>(
                context,
                listen: false,
              );
              await achievementService.updateProgress('profile_complete', 100);
            } catch (_) {}
          }
        }
      }

      final cleanData = Map<String, dynamic>.from(_profileData);
      cleanData.remove('latest_weight');
      for (final key in [
        'height',
        'weight',
        'arm_circumference',
        'chest_circumference',
        'waist_circumference',
        'hip_circumference',
      ]) {
        if (cleanData[key] == '' || cleanData[key] == null) {
          cleanData.remove(key);
        }
      }
      if (_originalData['username'] == cleanData['username']) {
        cleanData.remove('username');
      }
      final updated = await SimpleProfileService.updateProfile(cleanData);
      if (!updated) return false;
      if (!mounted) return avatarSaved;
      SafeSetState.call(this, () {
        _originalData
          ..clear()
          ..addAll(_profileData);
      });
      return avatarSaved;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('_saveProfileData error: $e');
      }
      rethrow;
    }
  }

  void _onFieldChanged(String key, dynamic value) {
    setState(() {
      _profileData[key] = value;
    });
    _autoSaveDebounce?.cancel();
    _autoSaveDebounce = Timer(
      const Duration(milliseconds: 800),
      () {
        unawaited(
          _saveProfileData().catchError((Object e) {
            debugPrint('Auto-save error: $e');
            return false;
          }),
        );
      },
    );
  }

  Future<void> _showPersianBirthDatePicker() async {
    DateTime? birthDate;
    if (_profileData['birth_date'] != null) {
      try {
        final dateStr = _profileData['birth_date'].toString();
        if (dateStr.isNotEmpty && dateStr != 'null') {
          birthDate = DateTime.parse(dateStr);
        }
      } catch (_) {}
    }

    await ProfileBirthDateWidget.showPersianBirthDatePicker(
      context,
      birthDate,
      (dateStr) => _onFieldChanged('birth_date', dateStr),
    );
  }

  Widget _buildBirthDateField() {
    return ProfileBirthDateWidget.buildBirthDateField(
      context,
      _profileData,
      _showPersianBirthDatePicker,
    );
  }

  Widget _buildProfileForm(GymTokens t) {
    final userId = (_profileData['id'] ?? '').toString();
    return Form(
      key: _formKey,
      child: Column(
        children: [
          if (userId.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: GymSpacing.lg),
              child: WeightChart(
                key: ValueKey<String>('edit_chart_$_weightChartEpoch'),
                userId: userId,
                currentWeight:
                    (_profileData['latest_weight'] as num?)?.toDouble() ??
                    double.tryParse((_profileData['weight'] ?? '').toString()),
                minPointsExclusive: 0,
              ),
            ),
            const SizedBox(height: GymSpacing.md),
          ],
          ProfileFormWidgets.buildFormSection('اطلاعات شخصی', [
            ProfileFormWidgets.buildTextField(
              'first_name',
              'نام',
              LucideIcons.user,
              _profileData,
              (value) => _onFieldChanged('first_name', value),
            ),
            ProfileFormWidgets.buildTextField(
              'last_name',
              'نام خانوادگی',
              LucideIcons.user,
              _profileData,
              (value) => _onFieldChanged('last_name', value),
            ),
            ProfileFormWidgets.buildDropdownField(
              'gender',
              'جنسیت',
              LucideIcons.user,
              ['male', 'female', 'other'],
              _profileData,
              (value) => _onFieldChanged('gender', value),
            ),
            _buildBirthDateField(),
            ProfileFormWidgets.buildDropdownField(
              'activity_level',
              'میزان فعالیت',
              LucideIcons.activity,
              ['sedentary', 'light', 'moderate', 'active', 'very_active'],
              _profileData,
              (value) => _onFieldChanged('activity_level', value),
            ),
            ProfileFormWidgets.buildTextArea(
              'bio',
              'بیوگرافی',
              LucideIcons.fileText,
              _profileData,
              (value) => _onFieldChanged('bio', value),
            ),
          ]),
          ProfileFormWidgets.buildFormSection('اطلاعات فیزیکی و اندازه‌گیری', [
            ProfileWeightControlsWidget(
              onAddWeightPressed: _showWeightGuidanceDialog,
              onWeightHistoryPressed: _showWeightHistoryDialog,
            ),
            ProfileFormWidgets.buildNumberField(
              'height',
              'قد (سانتی‌متر)',
              LucideIcons.ruler,
              _profileData,
              (value) => _onFieldChanged(
                'height',
                value.isEmpty ? null : double.tryParse(value),
              ),
            ),
            ProfileFormWidgets.buildWeightField(
              'weight',
              'وزن فعلی',
              LucideIcons.scale,
              _profileData,
              () => WeightWidgets.showWeightGuidanceDialog(
                context,
                _addWeightRecord,
              ),
            ),
            ProfileFormWidgets.buildNumberField(
              'arm_circumference',
              'دور بازو (سانتی‌متر)',
              LucideIcons.circle,
              _profileData,
              (value) => _onFieldChanged(
                'arm_circumference',
                value.isEmpty ? null : double.tryParse(value),
              ),
            ),
            ProfileFormWidgets.buildNumberField(
              'chest_circumference',
              'دور سینه (سانتی‌متر)',
              LucideIcons.heart,
              _profileData,
              (value) => _onFieldChanged(
                'chest_circumference',
                value.isEmpty ? null : double.tryParse(value),
              ),
            ),
            ProfileFormWidgets.buildNumberField(
              'waist_circumference',
              'دور کمر (سانتی‌متر)',
              LucideIcons.circle,
              _profileData,
              (value) => _onFieldChanged(
                'waist_circumference',
                value.isEmpty ? null : double.tryParse(value),
              ),
            ),
            ProfileFormWidgets.buildNumberField(
              'hip_circumference',
              'دور باسن (سانتی‌متر)',
              LucideIcons.circle,
              _profileData,
              (value) => _onFieldChanged(
                'hip_circumference',
                value.isEmpty ? null : double.tryParse(value),
              ),
            ),
          ]),
          const SizedBox(height: GymSpacing.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: GymSpacing.lg),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: () async {
                  _autoSaveDebounce?.cancel();
                  try {
                    await _saveProfileData(context);
                    if (!mounted) return;
                    setState(() => _isEditing = false);
                  } catch (e) {
                    if (!mounted) return;
                    _showSnackBar(
                      GymErrorCopy.from(
                        e,
                        fallback: 'ذخیره اطلاعات انجام نشد؛ دوباره تلاش کنید.',
                      ),
                      isError: true,
                    );
                  }
                },
                style: FilledButton.styleFrom(
                  backgroundColor: t.accent,
                  foregroundColor: t.onAccent,
                  elevation: 0,
                  shape: const RoundedRectangleBorder(
                    borderRadius: GymRadius.radiusSm,
                  ),
                ),
                child: Text(
                  'ذخیره و بازگشت',
                  style: GymTypography.control.copyWith(color: t.onAccent),
                ),
              ),
            ),
          ),
          const SizedBox(height: GymSpacing.xxxl),
        ],
      ),
    );
  }

  Widget _buildLoadingView(GymTokens t) {
    return Center(
      child: CircularProgressIndicator(color: t.accent),
    );
  }

  Widget _buildLoadErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(GymSpacing.xxl),
        child: ReadingColumn(
          maxWidth: 440,
          alignment: AlignmentDirectional.center,
          child: GymErrorState(
            title: 'پروفایل بارگذاری نشد',
            message: 'اتصال اینترنت را بررسی کنید و دوباره تلاش کنید.',
            onRetry: () => unawaited(_loadProfileData()),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final role = (_profileData['role'] ?? 'athlete').toString();
    final canGoBack = Navigator.of(context).canPop();

    return PopScope(
      canPop: !_isEditing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _autoSaveDebounce?.cancel();
        unawaited(() async {
          try {
            await _saveProfileData(context);
          } catch (_) {}
          if (!mounted) return;
          setState(() => _isEditing = false);
        }());
      },
      child: Scaffold(
      backgroundColor: t.bg,
      body: _isLoading && _profileData.isEmpty
          ? _buildLoadingView(t)
          : _loadFailed && _profileData.isEmpty
          ? _buildLoadErrorView()
          : SingleChildScrollView(
              child: Column(
                children: [
                  if (!_isEditing) ...[
                    ModernProfileHeader(
                      profileData: _profileData,
                      avatarPreviewBytes: _avatarPicked?.bytes,
                      avatarUploading:
                          _avatarUploadStatus == AvatarUploadStatus.uploading,
                      avatarSuccess:
                          _avatarUploadStatus == AvatarUploadStatus.success,
                      avatarError: _avatarUploadError,
                      onBackTap: canGoBack
                          ? () => Navigator.of(context).maybePop()
                          : null,
                      onImageTap:
                          (_avatarUploadStatus ==
                                  AvatarUploadStatus.uploading ||
                              _avatarUploadStatus == AvatarUploadStatus.success)
                          ? () {}
                          : _pickImage,
                      onRetryAvatar: _retryAvatarUpload,
                      onEditTap: () => setState(() => _isEditing = true),
                      onSettingsTap: () =>
                          Navigator.pushNamed(context, '/settings'),
                      ranking: _userRanking,
                    ),
                    if (role == 'athlete')
                      ModernProfileActions(
                        onFriendsTap: () => Navigator.pushNamed(
                          context,
                          '/my-club',
                          arguments: {'initialTab': 2},
                        ),
                        onMessagesTap: () =>
                            Navigator.pushNamed(context, '/conversations'),
                        onRequestsTap: () => Navigator.pushNamed(
                          context,
                          '/my-club',
                          arguments: {'initialTab': 2},
                        ),
                      ),
                    if (role == 'trainer') ...[
                      const SizedBox(height: GymSpacing.lg),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: GymSpacing.lg,
                        ),
                        child: ModernTrainerKpiDashboard(
                          profileData: _profileData,
                          kpis: _trainerKpis,
                          onOpenTrainerRanking: () =>
                              Navigator.pushNamed(context, '/trainer-ranking'),
                          onOpenTrainerDashboard: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const TrainerDashboardScreen(),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (role == 'athlete')
                      ModernGamificationStats(
                        ranking: _userRanking,
                        breakdown: _scoreBreakdown,
                        onViewLeaderboard: () =>
                            Navigator.pushNamed(context, '/ranking'),
                      ),
                    ModernPhysicalStats(profileData: _profileData),
                    if ((_profileData['id'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: GymSpacing.md),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: GymSpacing.lg,
                        ),
                        child: WeightChart(
                          key: ValueKey<int>(_weightChartEpoch),
                          userId: _profileData['id'].toString(),
                          currentWeight:
                              (_profileData['latest_weight'] as num?)
                                  ?.toDouble() ??
                              double.tryParse(
                                (_profileData['weight'] ?? '').toString(),
                              ),
                          minPointsExclusive: 1,
                        ),
                      ),
                    ],
                    const SizedBox(height: 80),
                  ],
                  if (_isEditing) ...[
                    SafeArea(
                      bottom: false,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: GymSpacing.sm,
                          vertical: GymSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: t.surface,
                          border: Border(
                            bottom: BorderSide(color: t.borderSubtle),
                          ),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'بازگشت',
                              onPressed: () async {
                                _autoSaveDebounce?.cancel();
                                try {
                                  await _saveProfileData(context);
                                } catch (_) {}
                                if (!mounted) return;
                                setState(() => _isEditing = false);
                              },
                              icon: Icon(
                                GymIcons.back,
                                color: t.textPrimary,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: GymSpacing.xs),
                            Text(
                              'ویرایش پروفایل',
                              style: GymTypography.heading.copyWith(
                                color: t.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: 'بستن',
                              onPressed: () async {
                                _autoSaveDebounce?.cancel();
                                try {
                                  await _saveProfileData(context);
                                } catch (_) {}
                                if (!mounted) return;
                                setState(() => _isEditing = false);
                              },
                              icon: Icon(
                                LucideIcons.x,
                                color: t.textSecondary,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: GymSpacing.md),
                    _buildProfileForm(t),
                  ],
                ],
              ),
            ),
      ),
    );
  }
}
