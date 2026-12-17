import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_segmented_control.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/services/app_feedback_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/theme/theme_provider.dart';
import 'package:gymaipro/utils/support_launcher.dart';
import 'package:gymaipro/widgets/comprehensive_cache_info_widget.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLoading = true;
  bool _notificationsEnabled = true;
  bool _soundEnabled = true;
  bool _chatInAppSoundsEnabled = true;
  bool _vibrationEnabled = true;
  String _appVersion = '۱٫۰٫۰';

  @override
  void initState() {
    super.initState();
    unawaited(_loadSettings());
    unawaited(_loadVersion());
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      if (info.version.isNotEmpty) {
        setState(() => _appVersion = GymNumbers.digits(info.version));
      }
    } catch (_) {}
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
        _soundEnabled =
            prefs.getBool(AppFeedbackService.soundEnabledKey) ?? true;
        _chatInAppSoundsEnabled =
            prefs.getBool(AppFeedbackService.chatInAppSoundsKey) ?? true;
        _vibrationEnabled =
            prefs.getBool(AppFeedbackService.vibrationEnabledKey) ?? true;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading settings: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('notifications_enabled', _notificationsEnabled);
      await prefs.setBool(AppFeedbackService.soundEnabledKey, _soundEnabled);
      await prefs.setBool(
        AppFeedbackService.chatInAppSoundsKey,
        _chatInAppSoundsEnabled,
      );
      await prefs.setBool(
        AppFeedbackService.vibrationEnabledKey,
        _vibrationEnabled,
      );
    } catch (e) {
      debugPrint('Error saving settings: $e');
      if (!mounted) return;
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
            onPressed: () => Navigator.pop(context),
            tooltip: 'بازگشت',
          ),
          title: Text(
            'تنظیمات',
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
                      // ظاهر برنامه — کنترل سه‌حالته متصل
                      _SectionLabel('ظاهر برنامه'),
                      const SizedBox(height: 8),
                      Consumer<ThemeProvider>(
                        builder: (context, themeProvider, _) {
                          return GymSegmentedControl<ThemeMode>(
                            selected: themeProvider.themeMode,
                            onChanged: (mode) {
                              unawaited(themeProvider.setThemeMode(mode));
                            },
                            options: const [
                              GymSegmentOption<ThemeMode>(
                                value: ThemeMode.system,
                                label: 'سیستم',
                                icon: LucideIcons.smartphone,
                              ),
                              GymSegmentOption<ThemeMode>(
                                value: ThemeMode.light,
                                label: 'روشن',
                                icon: LucideIcons.sun,
                              ),
                              GymSegmentOption<ThemeMode>(
                                value: ThemeMode.dark,
                                label: 'تیره',
                                icon: LucideIcons.moon,
                              ),
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 24),
                      _SectionLabel('اعلان‌ها و بازخورد'),
                      const SizedBox(height: 8),
                      _SettingsGroup(
                        children: [
                          _SwitchRow(
                            icon: LucideIcons.bell,
                            title: 'اعلان‌ها',
                            subtitle: kIsWeb
                                ? 'نمایش اعلان‌های داخل برنامه'
                                : 'دریافت اعلان‌های برنامه',
                            value: _notificationsEnabled,
                            onChanged: (v) {
                              setState(() => _notificationsEnabled = v);
                              unawaited(_saveSettings());
                            },
                          ),
                          _SwitchRow(
                            icon: LucideIcons.volume2,
                            title: 'صدای اعلان',
                            subtitle: 'پخش صدا هنگام دریافت اعلان',
                            value: _soundEnabled,
                            onChanged: (v) {
                              setState(() => _soundEnabled = v);
                              unawaited(_saveSettings());
                            },
                          ),
                          _SwitchRow(
                            icon: LucideIcons.messageCircle,
                            title: 'صداهای گفتگو',
                            subtitle: 'صدای ملایم ارسال و دریافت در گفتگو',
                            value: _chatInAppSoundsEnabled,
                            onChanged: (v) {
                              setState(() => _chatInAppSoundsEnabled = v);
                              unawaited(_saveSettings());
                            },
                          ),
                          if (!kIsWeb)
                            _SwitchRow(
                              icon: LucideIcons.vibrate,
                              title: 'لرزش لمسی',
                              subtitle: 'بازخورد لمسی و لرزش اعلان‌ها',
                              value: _vibrationEnabled,
                              onChanged: (v) {
                                setState(() => _vibrationEnabled = v);
                                unawaited(_saveSettings());
                              },
                            ),
                        ],
                      ),
                      if (kIsWeb) ...[
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'در وب‌اپ iOS اعلان سیستمی فعال نیست، اما اعلان‌ها و پیام‌های داخل برنامه به‌طور کامل کار می‌کنند.',
                            style: GymTypography.meta.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),
                      _SectionLabel('ذخیره‌سازی'),
                      const SizedBox(height: 8),
                      if (kIsWeb)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'در نسخه وب، اطلاعات سبک نشست در مرورگر ذخیره می‌شود و فایل‌های دانلودشده مستقیم در پوشه دانلود مرورگر ذخیره می‌گردند.',
                            style: GymTypography.meta.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                        )
                      else
                        const ComprehensiveCacheInfoWidget(),

                      const SizedBox(height: 24),
                      _SectionLabel('درباره و قوانین'),
                      const SizedBox(height: 8),
                      _SettingsGroup(
                        children: [
                          _NavRow(
                            icon: LucideIcons.package,
                            title: 'نسخه اپلیکیشن',
                            subtitle: _appVersion,
                          ),
                          _NavRow(
                            icon: LucideIcons.shield,
                            title: 'حریم خصوصی',
                            subtitle: 'نحوه حفاظت و استفاده از داده‌های شما',
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/privacy-policy',
                            ),
                          ),
                          _NavRow(
                            icon: LucideIcons.fileText,
                            title: 'قوانین استفاده',
                            subtitle: 'شرایط و مسئولیت‌های استفاده از سامانه',
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/terms-of-service',
                            ),
                          ),
                          _NavRow(
                            icon: LucideIcons.bookOpen,
                            title: 'مجوزهای متن‌باز',
                            subtitle: 'بسته‌های نرم‌افزاری استفاده‌شده',
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/open-source-licenses',
                            ),
                          ),
                          _NavRow(
                            icon: LucideIcons.sparkles,
                            title: 'درباره جیم‌ای‌آی',
                            subtitle: 'معرفی برنامه، بازخورد و تماس',
                            onTap: () =>
                                Navigator.pushNamed(context, '/about-app'),
                          ),
                          _NavRow(
                            icon: LucideIcons.phone,
                            title: 'پشتیبانی و ارتباط با ما',
                            subtitle: SupportLauncher.supportPhone.isNotEmpty
                                ? GymNumbers.digits(
                                    SupportLauncher.supportPhone,
                                  )
                                : '۰۹۹۱۶۳۹۰۷۶۷',
                            onTap: () => SupportLauncher.openBestContact(
                              context,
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: GymTypography.metaStrong.copyWith(color: t.textSecondary),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});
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

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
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

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                    style: GymTypography.meta.tabular.copyWith(
                      color: t.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(LucideIcons.chevronLeft, size: 18, color: t.textTertiary),
          ],
        ),
      ),
    );
  }
}
