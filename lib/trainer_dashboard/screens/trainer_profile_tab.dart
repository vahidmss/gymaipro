import 'package:flutter/material.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/profile/models/user_profile.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/screens/certificate_upload_screen.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/trainer_ranking/models/certificate.dart';
import 'package:gymaipro/trainer_ranking/services/certificate_service.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Trainer Profile, Credentials & Student Reviews Console.
class TrainerProfileTab extends StatefulWidget {
  const TrainerProfileTab({
    super.key,
    this.onPreviewPublicProfile,
    this.onDataChanged,
  });

  final VoidCallback? onPreviewPublicProfile;
  final VoidCallback? onDataChanged;

  @override
  State<TrainerProfileTab> createState() => _TrainerProfileTabState();
}

class _TrainerProfileTabState extends State<TrainerProfileTab> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _bioCtrl = TextEditingController();
  final TextEditingController _expCtrl = TextEditingController();

  static const List<String> _allSpecs = <String>[
    'بدنسازی',
    'رژیم غذایی',
    'مشاوره',
    'کاهش وزن',
    'فیتنس',
    'پاورلیفتینگ',
    'حرکات اصلاحی',
    'تمرین در منزل',
  ];

  final Set<String> _selectedSpecs = <String>{};
  bool _loading = true;
  bool _saving = false;
  UserProfile? _profile;
  List<Certificate> _certificates = <Certificate>[];
  TrainerReviewsSummary? _reviews;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _bioCtrl.dispose();
    _expCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    SafeSetState.call(this, () => _loading = true);
    try {
      final profMap = await SimpleProfileService.getCurrentProfile();
      final trainerProfileId = (profMap?['id']?.toString()) ??
          GymBackend.instance.client.auth.currentUser?.id;
      final results = await Future.wait<Object?>([
        if (trainerProfileId != null && trainerProfileId.isNotEmpty)
          CertificateService.getAllTrainerCertificates(trainerProfileId)
        else
          Future.value(<Certificate>[]),
        TrainerConsoleService.instance
            .getMyReviews()
            .then<TrainerReviewsSummary?>((v) => v)
            .catchError((_) => null),
      ]);

      final prof = profMap != null ? UserProfile.fromJson(profMap) : null;
      final certs = (results[0] as List<Certificate>?) ?? <Certificate>[];
      final reviews = results[1] as TrainerReviewsSummary?;

      SafeSetState.call(this, () {
        _profile = prof;
        _bioCtrl.text = prof?.bio ?? '';
        _expCtrl.text = prof?.experienceYears?.toString() ?? '';
        _selectedSpecs
          ..clear()
          ..addAll(prof?.specializations ?? const <String>[]);
        _certificates = certs;
        _reviews = reviews;
        _loading = false;
      });
    } catch (_) {
      SafeSetState.call(this, () => _loading = false);
    }
  }

  String _normalizeDigits(String raw) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final buf = StringBuffer();
    for (final code in raw.runes) {
      final ch = String.fromCharCode(code);
      final faIdx = fa.indexOf(ch);
      if (faIdx >= 0) {
        buf.write(faIdx);
        continue;
      }
      final arIdx = ar.indexOf(ch);
      if (arIdx >= 0) {
        buf.write(arIdx);
        continue;
      }
      if (code >= 48 && code <= 57) buf.write(ch);
    }
    return buf.toString();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false) || _saving) return;
    final exp = int.tryParse(_normalizeDigits(_expCtrl.text)) ?? 0;
    if (exp < 0 || exp > 60) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'سابقه مربیگری باید عددی بین ۰ تا ۶۰ سال باشد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      return;
    }
    SafeSetState.call(this, () => _saving = true);
    try {
      final ok = await SimpleProfileService.updateProfile(<String, dynamic>{
        'bio': _bioCtrl.text.trim(),
        'experience_years': exp,
        'specializations': _selectedSpecs.toList(),
      });
      if (!mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ذخیره اطلاعات پروفایل انجام نشد. لطفاً دوباره تلاش کنید.',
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
            'اطلاعات حرفه‌ای مربی ذخیره شد',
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

  Future<void> _confirmDeleteCertificate(Certificate cert) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'حذف مدرک',
          style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 15),
        ),
        content: Text(
          'آیا از حذف مدرک «${cert.title}» اطمینان دارید؟',
          style: const TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await CertificateService.deleteCertificate(cert.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'مدرک حذف شد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      await _loadAll();
      widget.onDataChanged?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'خطا در حذف مدرک: $e',
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
    }
  }

  Future<void> _openCertificateUpload() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const CertificateUploadScreen(),
      ),
    );
    if (!mounted) return;
    await _loadAll();
    widget.onDataChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 1100 ? 24.0 : 14.0;

    if (_loading && _profile == null) {
      return ListView(
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 28),
        children: const [
          TrainerSkeletonBox(height: 78, radius: 18),
          SizedBox(height: 14),
          TrainerSkeletonBox(height: 200, radius: 16),
          SizedBox(height: 14),
          TrainerSkeletonBox(height: 150, radius: 16),
        ],
      );
    }

    final approvedCerts =
        _certificates.where((c) => c.status == CertificateStatus.approved).length;
    final reviews = _reviews;

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: Form(
        key: _formKey,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
          children: [
            TrainerModuleHero(
              title: 'پروفایل حرفه‌ای، مدارک و اعتبار',
              subtitle:
                  'بیوگرافی، تخصص‌ها، مدارک رسمی و بازخورد واقعی شاگردان شما',
              icon: LucideIcons.award,
              badgeLabel: approvedCerts > 0
                  ? '${TrainerConsoleFormat.count(approvedCerts)} مدرک تأییدشده'
                  : 'در انتظار مدرک',
              badgeTone:
                  approvedCerts > 0 ? TrainerTone.success : TrainerTone.warning,
              onRefresh: _loadAll,
              primaryAction: widget.onPreviewPublicProfile == null
                  ? null
                  : TrainerHeroAction(
                      label: 'ویترین عمومی من',
                      icon: LucideIcons.eye,
                      onPressed: widget.onPreviewPublicProfile!,
                    ),
            ),
            const SizedBox(height: 16),

            // 1. Bio, Experience & Specializations
            const TrainerSectionHeader(
              title: 'معرفی و تخصص‌های مربیگری',
              subtitle: 'این اطلاعات مستقیماً در صفحه عمومی مربی نمایش داده می‌شوند',
              icon: LucideIcons.userRound,
            ),
            const SizedBox(height: 10),
            TrainerPanel(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _bioCtrl,
                    maxLines: 4,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13,
                      color: p.textPrimary,
                    ),
                    decoration: InputDecoration(
                      labelText: 'بیوگرافی و سبک مربیگری',
                      hintText:
                          'سوابق قهرمانی، روش طراحی برنامه و حوزه‌های تخصصی خود را بنویسید...',
                      filled: true,
                      fillColor: p.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: p.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _expCtrl,
                    keyboardType: TextInputType.number,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13,
                      color: p.textPrimary,
                    ),
                    decoration: InputDecoration(
                      labelText: 'سابقه مربیگری (سال)',
                      hintText: 'مثلاً 6',
                      filled: true,
                      fillColor: p.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: p.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'حوزه‌های تخصصی',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _allSpecs.map((spec) {
                      final active = _selectedSpecs.contains(spec);
                      return FilterChip(
                        selected: active,
                        label: Text(
                          spec,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 12,
                            fontWeight:
                                active ? FontWeight.w800 : FontWeight.w600,
                            color: active ? p.accent : p.textSecondary,
                          ),
                        ),
                        selectedColor: p.accentSoft,
                        backgroundColor: p.surfaceElevated,
                        checkmarkColor: p.accent,
                        side: BorderSide(
                          color: active ? p.accentBorder : p.border,
                        ),
                        onSelected: (v) {
                          SafeSetState.call(this, () {
                            if (v) {
                              _selectedSpecs.add(spec);
                            } else {
                              _selectedSpecs.remove(spec);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    icon: const Icon(LucideIcons.save, size: 16),
                    label: Text(
                      _saving ? 'در حال ذخیره...' : 'ذخیره اطلاعات پروفایل',
                      style: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. Certificates & Verification
            TrainerSectionHeader(
              title: 'مدارک و گواهینامه‌های رسمی',
              subtitle: 'تأیید مدارک باعث دریافت تیک تأیید و افزایش رتبه شما می‌شود',
              icon: LucideIcons.badgeCheck,
              trailing: TextButton.icon(
                onPressed: _openCertificateUpload,
                icon: Icon(LucideIcons.upload, size: 15, color: p.accent),
                label: Text(
                  'آپلود مدرک',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.accent,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_certificates.isEmpty)
              TrainerEmptyPanel(
                icon: LucideIcons.fileBadge,
                title: 'هنوز مدرکی بارگذاری نکرده‌اید',
                subtitle:
                    'مدرک فدراسیون یا دوره‌های معتبر مربیگری خود را بارگذاری کنید تا نشان تأیید دریافت کنید.',
                actionLabel: 'بارگذاری مدرک جدید',
                onAction: _openCertificateUpload,
              )
            else
              TrainerPanel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < _certificates.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: p.borderSubtle),
                      _CertificateRow(
                        cert: _certificates[i],
                        onDelete: _certificates[i].status !=
                                CertificateStatus.approved
                            ? () => _confirmDeleteCertificate(_certificates[i])
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 20),

            // 3. Student Reviews & Rating Distribution (surfaced for the first time!)
            const TrainerSectionHeader(
              title: 'نظرات و امتیازات شاگردان',
              subtitle: 'بازخورد واقعی شاگردانی که با شما همکاری داشته‌اند',
              icon: LucideIcons.star,
            ),
            const SizedBox(height: 10),
            if (reviews == null || reviews.reviewsCount == 0)
              const TrainerEmptyPanel(
                icon: LucideIcons.messageSquareHeart,
                title: 'هنوز نظری ثبت نشده است',
                subtitle:
                    'پس از تحویل برنامه و همکاری با شاگردان، امتیاز و نظرات آن‌ها اینجا نمایش داده می‌شود.',
              )
            else ...[
              _ReviewsDistributionCard(summary: reviews),
              const SizedBox(height: 10),
              TrainerPanel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0;
                        i < reviews.items.length && i < 15;
                        i++) ...[
                      if (i > 0) Divider(height: 1, color: p.borderSubtle),
                      _ReviewRow(item: reviews.items[i]),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CertificateRow extends StatelessWidget {
  const _CertificateRow({required this.cert, this.onDelete});

  final Certificate cert;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final (String label, TrainerTone tone) = switch (cert.status) {
      CertificateStatus.approved => ('تأییدشده', TrainerTone.success),
      CertificateStatus.rejected => ('ردشده', TrainerTone.danger),
      CertificateStatus.pending => ('در حال بررسی', TrainerTone.warning),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: p.tone(tone).bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.tone(tone).border),
                ),
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(LucideIcons.award, size: 17, color: p.tone(tone).fg),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cert.title,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    if (cert.issuingOrganization != null &&
                        cert.issuingOrganization!.isNotEmpty)
                      Text(
                        cert.issuingOrganization!,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11,
                          color: p.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              TrainerStatusPill(label: label, tone: tone, compact: true),
              if (onDelete != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'حذف مدرک',
                  onPressed: onDelete,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    LucideIcons.trash2,
                    size: 16,
                    color: p.tone(TrainerTone.danger).fg,
                  ),
                ),
              ],
            ],
          ),
          if (cert.status == CertificateStatus.rejected &&
              cert.rejectionReason != null &&
              cert.rejectionReason!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: p.tone(TrainerTone.danger).bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.tone(TrainerTone.danger).border),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Text(
                  'دلیل رد: ${cert.rejectionReason!.trim()}',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11.5,
                    color: p.tone(TrainerTone.danger).fg,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewsDistributionCard extends StatelessWidget {
  const _ReviewsDistributionCard({required this.summary});

  final TrainerReviewsSummary summary;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return TrainerPanel(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                TrainerConsoleFormat.toPersianDigits(
                  summary.averageRating.toStringAsFixed(1),
                ),
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: p.accent,
                  fontFeatures: TrainerConsoleFormat.tabularFigures,
                ),
              ),
              Text(
                'از ${TrainerConsoleFormat.count(summary.reviewsCount)} نظر',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 11.5,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              children: [
                for (var star = 5; star >= 1; star--) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 34,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                TrainerConsoleFormat.count(star),
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: p.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(LucideIcons.star, size: 11, color: p.accent),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: summary.reviewsCount > 0
                                  ? (summary.distribution['$star'] ?? 0) /
                                      summary.reviewsCount
                                  : 0,
                              minHeight: 6,
                              backgroundColor: p.borderSubtle,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(p.accent),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 22,
                          child: Text(
                            TrainerConsoleFormat.count(
                              summary.distribution['$star'] ?? 0,
                            ),
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 10.5,
                              color: p.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.item});

  final TrainerReviewItem item;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TrainerAvatar(
                name: item.athlete.displayName,
                imageUrl: item.athlete.avatarUrl,
                size: 34,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.athlete.displayName,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      TrainerConsoleFormat.jalaliDate(item.createdAt),
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 10.5,
                        color: p.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              TrainerStatusPill(
                label: TrainerConsoleFormat.count(item.rating),
                icon: LucideIcons.star,
                tone: TrainerTone.brand,
                compact: true,
              ),
            ],
          ),
          if (item.comment != null && item.comment!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              item.comment!.trim(),
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.5,
                color: p.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
