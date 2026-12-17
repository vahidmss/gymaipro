import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/notification/models/notification_model.dart';
import 'package:gymaipro/notification/services/notification_sync_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  NotificationSettingsModel _settings = NotificationSettingsModel();
  bool _isLoading = true;
  bool _isSaving = false;
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSettings());
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final settingsJson = prefs.getString('notification_settings');

      if (settingsJson != null) {
        final decoded = json.decode(settingsJson);
        if (decoded is! Map || !mounted) return;
        final settingsMap = Map<String, dynamic>.from(decoded);
        setState(() {
          _settings = NotificationSettingsModel(
            workoutReminders:
                (settingsMap['workout_reminders'] as bool?) ?? true,
            mealReminders: (settingsMap['meal_reminders'] as bool?) ?? true,
            weightReminders: (settingsMap['weight_reminders'] as bool?) ?? true,
            chatNotifications:
                (settingsMap['chat_notifications'] as bool?) ?? true,
            achievementNotifications:
                (settingsMap['achievement_notifications'] as bool?) ?? true,
            generalNotifications:
                (settingsMap['general_notifications'] as bool?) ?? true,
            soundEnabled: (settingsMap['sound_enabled'] as bool?) ?? true,
            vibrationEnabled:
                (settingsMap['vibration_enabled'] as bool?) ?? true,
          );
        });
      }
    } catch (e) {
      debugPrint('Error loading notification settings: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveSettings() async {
    if (_isSaving || !mounted) return;

    try {
      setState(() => _isSaving = true);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'notification_settings',
        json.encode({
          'workout_reminders': _settings.workoutReminders,
          'meal_reminders': _settings.mealReminders,
          'weight_reminders': _settings.weightReminders,
          'chat_notifications': _settings.chatNotifications,
          'achievement_notifications': _settings.achievementNotifications,
          'general_notifications': _settings.generalNotifications,
          'sound_enabled': _settings.soundEnabled,
          'vibration_enabled': _settings.vibrationEnabled,
        }),
      );

      try {
        await NotificationSyncService.syncSettingsToDatabase().timeout(
          const Duration(seconds: 3),
        );
      } catch (syncError) {
        debugPrint('Sync failed but app continues: $syncError');
      }
    } catch (e) {
      debugPrint('Error saving notification settings: $e');
      if (mounted) {
        final t = context.tokens;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'ذخیره تنظیمات با خطا روبه‌رو شد. لطفاً دوباره تلاش کنید.',
              style: GymTypography.meta.copyWith(color: t.textPrimary),
            ),
            backgroundColor: t.surface,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: t.danger.border),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _updateSetting(String key, bool value) {
    setState(() {
      switch (key) {
        case 'chat_notifications':
          _settings = _settings.copyWith(chatNotifications: value);
        case 'workout_reminders':
          _settings = _settings.copyWith(workoutReminders: value);
        case 'meal_reminders':
          _settings = _settings.copyWith(mealReminders: value);
        case 'weight_reminders':
          _settings = _settings.copyWith(weightReminders: value);
        case 'achievement_notifications':
          _settings = _settings.copyWith(achievementNotifications: value);
        case 'general_notifications':
          _settings = _settings.copyWith(generalNotifications: value);
        case 'sound_enabled':
          _settings = _settings.copyWith(soundEnabled: value);
        case 'vibration_enabled':
          _settings = _settings.copyWith(vibrationEnabled: value);
      }
    });

    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 450), () {
      unawaited(_saveSettings());
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          systemOverlayStyle: context.systemOverlayStyle,
          backgroundColor: t.bg,
          foregroundColor: t.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          leading: IconButton(
            icon: Icon(LucideIcons.arrowRight, color: t.textPrimary, size: 22),
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'بازگشت',
          ),
          title: Text(
            'تنظیمات اعلان‌ها',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: t.borderSubtle),
          ),
        ),
        body: _isLoading
            ? Center(child: CircularProgressIndicator(color: t.accent))
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: ReadingColumn(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionTitle('انواع اعلان‌ها'),
                      const SizedBox(height: 8),
                      _GroupedCard(
                        children: [
                          _ToggleRow(
                            icon: LucideIcons.messageCircle,
                            title: 'پیام‌ها و گفتگوها',
                            subtitle: 'اعلان پیام‌های جدید از مربی و دوستان',
                            value: _settings.chatNotifications,
                            onChanged: (v) =>
                                _updateSetting('chat_notifications', v),
                          ),
                          _ToggleRow(
                            icon: LucideIcons.dumbbell,
                            title: 'یادآوری تمرین و برنامه',
                            subtitle: 'یادآوری جلسات تمرینی و برنامه‌های جدید',
                            value: _settings.workoutReminders,
                            onChanged: (v) =>
                                _updateSetting('workout_reminders', v),
                          ),
                          _ToggleRow(
                            icon: LucideIcons.utensils,
                            title: 'یادآوری وعده‌های غذایی',
                            subtitle: 'یادآوری ثبت تغذیه و برنامه غذایی',
                            value: _settings.mealReminders,
                            onChanged: (v) =>
                                _updateSetting('meal_reminders', v),
                          ),
                          _ToggleRow(
                            icon: LucideIcons.scale,
                            title: 'یادآوری ثبت وزن',
                            subtitle: 'یادآوری پیگیری هفتگی وزن بدن',
                            value: _settings.weightReminders,
                            onChanged: (v) =>
                                _updateSetting('weight_reminders', v),
                          ),
                          _ToggleRow(
                            icon: LucideIcons.award,
                            title: 'دستاوردها و پیشرفت',
                            subtitle: 'اعلان باز شدن دستاوردها و امتیازهای جدید',
                            value: _settings.achievementNotifications,
                            onChanged: (v) =>
                                _updateSetting('achievement_notifications', v),
                          ),
                          _ToggleRow(
                            icon: LucideIcons.megaphone,
                            title: 'اعلان‌های عمومی سامانه',
                            subtitle: 'اطلاعیه‌های مهم و به‌روزرسانی‌های برنامه',
                            value: _settings.generalNotifications,
                            onChanged: (v) =>
                                _updateSetting('general_notifications', v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _SectionTitle('صدا و لرزش'),
                      const SizedBox(height: 8),
                      _GroupedCard(
                        children: [
                          _ToggleRow(
                            icon: LucideIcons.volume2,
                            title: 'صدای اعلان',
                            subtitle: 'پخش صدا هنگام دریافت اعلان',
                            value: _settings.soundEnabled,
                            onChanged: (v) =>
                                _updateSetting('sound_enabled', v),
                          ),
                          _ToggleRow(
                            icon: LucideIcons.vibrate,
                            title: 'لرزش اعلان',
                            subtitle: 'لرزش گوشی هنگام دریافت اعلان',
                            value: _settings.vibrationEnabled,
                            onChanged: (v) =>
                                _updateSetting('vibration_enabled', v),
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        text,
        style: GymTypography.metaStrong.copyWith(color: t.textSecondary),
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 14,
                  endIndent: 14,
                  color: t.borderSubtle,
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Icon(icon, size: 20, color: t.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GymTypography.bodyStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
