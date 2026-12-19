import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Quiet-Chrome Trainer Services & Pricing Studio (single source of truth).
class TrainerServicesTab extends StatefulWidget {
  const TrainerServicesTab({
    super.key,
    this.onPreviewPublicProfile,
    this.onDataChanged,
  });

  final VoidCallback? onPreviewPublicProfile;
  final VoidCallback? onDataChanged;

  @override
  State<TrainerServicesTab> createState() => _TrainerServicesTabState();
}

class _TrainerServicesTabState extends State<TrainerServicesTab> {
  final TextEditingController _trainingCtrl = TextEditingController();
  final TextEditingController _dietCtrl = TextEditingController();
  final TextEditingController _consultingCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _enableTraining = true;
  bool _enableDiet = true;
  bool _enableConsulting = true;
  bool _enablePackage = true;
  int _packageDiscountPct = 10;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _trainingCtrl.dispose();
    _dietCtrl.dispose();
    _consultingCtrl.dispose();
    super.dispose();
  }

  int _parseToman(String raw) {
    final digits = raw
        .replaceAll('۰', '0')
        .replaceAll('۱', '1')
        .replaceAll('۲', '2')
        .replaceAll('۳', '3')
        .replaceAll('۴', '4')
        .replaceAll('۵', '5')
        .replaceAll('۶', '6')
        .replaceAll('۷', '7')
        .replaceAll('۸', '8')
        .replaceAll('۹', '9')
        .replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  int get _trainingCost => _enableTraining ? _parseToman(_trainingCtrl.text) : 0;
  int get _dietCost => _enableDiet ? _parseToman(_dietCtrl.text) : 0;
  int get _consultingCost =>
      _enableConsulting ? _parseToman(_consultingCtrl.text) : 0;
  bool get _canEnablePackage => _enableTraining && _enableDiet;
  int get _packageRawTotal => _trainingCost + _dietCost;
  int get _packageFinalCost =>
      (_packageRawTotal * (100 - _packageDiscountPct) / 100).floor();

  Future<void> _load() async {
    SafeSetState.call(this, () => _loading = true);
    try {
      final profile = await SimpleProfileService.getCurrentProfile();
      if (!mounted) return;
      if (profile != null) {
        final training = (profile['monthly_training_cost'] as num?)?.toInt() ?? 0;
        final diet = (profile['monthly_diet_cost'] as num?)?.toInt() ?? 0;
        final consulting =
            (profile['monthly_consulting_cost'] as num?)?.toInt() ?? 0;
        final discount =
            ((profile['package_discount_pct'] as num?)?.toInt() ?? 0)
                .clamp(0, 50);

        _trainingCtrl.text = training > 0 ? training.toString() : '';
        _dietCtrl.text = diet > 0 ? diet.toString() : '';
        _consultingCtrl.text = consulting > 0 ? consulting.toString() : '';
        _enableTraining = profile['service_training_enabled'] != false;
        _enableDiet = profile['service_diet_enabled'] != false;
        _enableConsulting =
            profile['service_consulting_enabled'] == true || consulting > 0;
        _enablePackage = (profile['service_package_enabled'] != false) &&
            _enableTraining &&
            _enableDiet;
        _packageDiscountPct = discount;
      }
    } finally {
      SafeSetState.call(this, () => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final user = GymBackend.instance.client.auth.currentUser;
    if (user == null) return;

    final training = _trainingCost;
    final diet = _dietCost;
    final consulting = _consultingCost;
    final packageEnabled = _canEnablePackage && _enablePackage;

    if (!_enableTraining && !_enableDiet && !_enableConsulting) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'حداقل یک خدمت باید فعال باشد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      return;
    }

    const minServiceToman = 1000;
    if ((_enableTraining && training < minServiceToman) ||
        (_enableDiet && diet < minServiceToman) ||
        (_enableConsulting && consulting < minServiceToman)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'حداقل تعرفه برای هر خدمت فعال باید ۱٬۰۰۰ تومان باشد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    SafeSetState.call(this, () => _saving = true);
    try {
      final ok = await SimpleProfileService.updateProfile(<String, dynamic>{
        'monthly_training_cost': training,
        'monthly_diet_cost': diet,
        'monthly_consulting_cost': consulting,
        'package_discount_pct': _packageDiscountPct,
        'package_final_cost': packageEnabled ? _packageFinalCost : 0,
        'service_training_enabled': _enableTraining,
        'service_diet_enabled': _enableDiet,
        'service_consulting_enabled': _enableConsulting,
        'service_package_enabled': packageEnabled,
      });
      if (!mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ذخیره تعرفه‌ها انجام نشد. لطفاً دوباره تلاش کنید.',
              style: TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            backgroundColor: AppTheme.errorColor,
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'تعرفه خدمات و پکیج‌ها با موفقیت ذخیره شد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      widget.onDataChanged?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            GymErrorCopy.from(e),
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
    } finally {
      SafeSetState.call(this, () => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 1100 ? 24.0 : 14.0;

    if (_loading) {
      return ListView(
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 28),
        children: const [
          TrainerSkeletonBox(height: 76, radius: 18),
          SizedBox(height: 14),
          TrainerSkeletonBox(height: 140, radius: 16),
          SizedBox(height: 10),
          TrainerSkeletonBox(height: 140, radius: 16),
        ],
      );
    }

    final activeCount = [
      _enableTraining,
      _enableDiet,
      _enableConsulting,
      _canEnablePackage && _enablePackage,
    ].where((e) => e).length;

    return ListView(
      padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
      children: [
        TrainerModuleHero(
          title: 'خدمات، تعرفه و پکیج‌ها',
          subtitle:
              'قیمت‌ها به تومان و به صورت یکپارچه هم در ویترین عمومی و هم در صفحه پرداخت اعمال می‌شوند',
          icon: LucideIcons.tags,
          badgeLabel: '${TrainerConsoleFormat.count(activeCount)} خدمت فعال',
          badgeTone: TrainerTone.brand,
          onRefresh: _load,
          primaryAction: widget.onPreviewPublicProfile == null
              ? null
              : TrainerHeroAction(
                  label: 'پیش‌نمایش ویترین',
                  icon: LucideIcons.eye,
                  onPressed: widget.onPreviewPublicProfile!,
                ),
        ),
        const SizedBox(height: 16),

        _ServicePriceCard(
          title: 'برنامه تمرینی ماهانه',
          subtitle: 'طراحی برنامه اختصاصی + پیگیری و اصلاح حرکات در طول ماه',
          icon: LucideIcons.dumbbell,
          tone: TrainerTone.brand,
          enabled: _enableTraining,
          controller: _trainingCtrl,
          onToggle: (v) => SafeSetState.call(this, () {
            _enableTraining = v;
            if (!_canEnablePackage) _enablePackage = false;
          }),
          onChanged: () => SafeSetState.call(this, () {}),
        ),
        const SizedBox(height: 10),

        _ServicePriceCard(
          title: 'برنامه غذایی ماهانه',
          subtitle: 'تنظیم رژیم، کالری، ماکروها و مکمل‌ها متناسب با هدف شاگرد',
          icon: LucideIcons.utensils,
          tone: TrainerTone.success,
          enabled: _enableDiet,
          controller: _dietCtrl,
          onToggle: (v) => SafeSetState.call(this, () {
            _enableDiet = v;
            if (!_canEnablePackage) _enablePackage = false;
          }),
          onChanged: () => SafeSetState.call(this, () {}),
        ),
        const SizedBox(height: 10),

        _ServicePriceCard(
          title: 'مشاوره و همراهی اختصاصی',
          subtitle: 'قیمت مستقل قابل تنظیم (یا تنظیم سریع ۵۰٪ برنامه تمرینی)',
          icon: LucideIcons.messageSquareHeart,
          tone: TrainerTone.info,
          enabled: _enableConsulting,
          controller: _consultingCtrl,
          onToggle: (v) => SafeSetState.call(this, () => _enableConsulting = v),
          onChanged: () => SafeSetState.call(this, () {}),
          helperAction: _trainingCost > 0
              ? TextButton(
                  onPressed: () {
                    _consultingCtrl.text = (_trainingCost ~/ 2).toString();
                    SafeSetState.call(this, () {});
                  },
                  child: Text(
                    'تنظیم ۵۰٪ تمرینی (${TrainerConsoleFormat.toman(_trainingCost ~/ 2)})',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: p.accent,
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 14),

        // Full Package Builder Card
        TrainerPanel(
          borderColor:
              _canEnablePackage && _enablePackage ? p.accentBorder : p.border,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: p.accentBorder),
                    ),
                    child: SizedBox(
                      width: 38,
                      height: 38,
                      child: Icon(
                        LucideIcons.packageCheck,
                        size: 18,
                        color: p.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'پکیج کامل (تمرینی + غذایی)',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          _canEnablePackage
                              ? 'ترکیب هر دو برنامه با تخفیف ویژه برای افزایش فروش'
                              : 'برای فعال‌سازی پکیج، هر دو خدمت تمرینی و غذایی را فعال کنید',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11.5,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _canEnablePackage && _enablePackage,
                    onChanged: _canEnablePackage
                        ? (v) => SafeSetState.call(this, () => _enablePackage = v)
                        : null,
                  ),
                ],
              ),
              if (_canEnablePackage && _enablePackage) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'تخفیف پکیج:',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    TrainerStatusPill(
                      label: '${TrainerConsoleFormat.count(_packageDiscountPct)}٪ تخفیف',
                      tone: TrainerTone.brand,
                      compact: true,
                    ),
                    const Spacer(),
                    Text(
                      TrainerConsoleFormat.toman(_packageFinalCost),
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: p.accent,
                        fontFeatures: TrainerConsoleFormat.tabularFigures,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _packageDiscountPct.toDouble(),
                  min: 0,
                  max: 50,
                  divisions: 10,
                  activeColor: p.accent,
                  onChanged: (v) => SafeSetState.call(
                    this,
                    () => _packageDiscountPct = v.round(),
                  ),
                ),
                if (_packageRawTotal > 0)
                  Text(
                    'مجموع عادی: ${TrainerConsoleFormat.toman(_packageRawTotal)} · سود شاگرد: ${TrainerConsoleFormat.toman(_packageRawTotal - _packageFinalCost)}',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 11.5,
                      color: p.textSecondary,
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        FilledButton.icon(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: p.accent,
            foregroundColor: p.onAccent,
            elevation: 0,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(LucideIcons.save, size: 17),
          label: Text(
            _saving ? 'در حال ذخیره...' : 'ذخیره تعرفه خدمات و پکیج‌ها',
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _ServicePriceCard extends StatelessWidget {
  const _ServicePriceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tone,
    required this.enabled,
    required this.controller,
    required this.onToggle,
    required this.onChanged,
    this.helperAction,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final TrainerTone tone;
  final bool enabled;
  final TextEditingController controller;
  final ValueChanged<bool> onToggle;
  final VoidCallback onChanged;
  final Widget? helperAction;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final colors = p.tone(tone);
    final normalizedDigits = controller.text
        .replaceAll('۰', '0')
        .replaceAll('۱', '1')
        .replaceAll('۲', '2')
        .replaceAll('۳', '3')
        .replaceAll('۴', '4')
        .replaceAll('۵', '5')
        .replaceAll('۶', '6')
        .replaceAll('۷', '7')
        .replaceAll('۸', '8')
        .replaceAll('۹', '9')
        .replaceAll(RegExp(r'[^0-9]'), '');
    final parsed = int.tryParse(normalizedDigits) ?? 0;

    return TrainerPanel(
      borderColor: enabled ? colors.border : p.borderSubtle,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: enabled ? colors.bg : p.surfaceElevated,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: enabled ? colors.border : p.border,
                  ),
                ),
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(
                    icon,
                    size: 18,
                    color: enabled ? colors.fg : p.textTertiary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: enabled ? p.textPrimary : p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(value: enabled, onChanged: onToggle),
            ],
          ),
          if (enabled) ...[
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩,،]')),
              ],
              onChanged: (_) => onChanged(),
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
                fontFeatures: TrainerConsoleFormat.tabularFigures,
              ),
              decoration: InputDecoration(
                labelText: 'تعرفه ماهانه (تومان)',
                hintText: 'مثلاً 1500000',
                suffixText: parsed > 0 ? TrainerConsoleFormat.toman(parsed) : null,
                filled: true,
                fillColor: p.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                  borderSide: BorderSide(color: p.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                  borderSide: BorderSide(color: p.border),
                ),
              ),
            ),
            if (helperAction != null)
              Align(alignment: Alignment.centerRight, child: helperAction),
          ],
        ],
      ),
    );
  }
}
