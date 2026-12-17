import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/ai/entitlement/coach_subscription_plan.dart';
import 'package:gymaipro/ai/screens/progress_analysis_history_screen.dart';
import 'package:gymaipro/ai/services/ai_progress_analysis_service.dart';
import 'package:gymaipro/ai/services/progress_analysis_limit_service.dart';
import 'package:gymaipro/ai/services/progress_analysis_storage_service.dart';
import 'package:gymaipro/ai/widgets/analysis_result_display.dart';
import 'package:gymaipro/ai/widgets/ai_hub_ui.dart';
import 'package:gymaipro/ai/widgets/progress_analysis_ui.dart';
import 'package:gymaipro/design_system/components/gym_segmented_control.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/coach/presentation/widgets/coach_plan_purchase_sheet.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

class AIProgressAnalysisScreen extends StatefulWidget {
  const AIProgressAnalysisScreen({super.key});

  @override
  State<AIProgressAnalysisScreen> createState() =>
      _AIProgressAnalysisScreenState();
}

class _AIProgressAnalysisScreenState extends State<AIProgressAnalysisScreen> {
  final AIProgressAnalysisService _analysisService =
      AIProgressAnalysisService();
  final ProgressAnalysisLimitService _limitService =
      ProgressAnalysisLimitService();
  final ProgressAnalysisStorageService _storageService =
      ProgressAnalysisStorageService();
  bool _isAnalyzing = false;
  String? _analysisResult;
  String? _errorMessage;
  int _selectedDays = 30;
  DateTime? _analysisDate;
  ProgressAnalysisLimitStats? _usageStats;

  @override
  void initState() {
    super.initState();
    _loadUsageStats();
    _loadLatestAnalysisForPeriod(_selectedDays);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // به‌روزرسانی آمار استفاده وقتی صفحه دوباره باز می‌شود
    _loadUsageStats();
  }

  Future<void> _loadUsageStats() async {
    final stats = await _limitService.getUsageStats();
    SafeSetState.call(this, () {
      _usageStats = stats;
    });
  }

  String _getPeriodLabel() {
    switch (_selectedDays) {
      case 7:
        return 'تحلیل هفتگی';
      case 30:
        return 'تحلیل ماهانه';
      case 90:
        return 'تحلیل سه‌ماهه';
      default:
        return 'تحلیل پیشرفت';
    }
  }

  String _formatPersianDate(DateTime date) {
    final jalali = Jalali.fromDateTime(date);
    final monthNames = [
      '',
      'فروردین',
      'اردیبهشت',
      'خرداد',
      'تیر',
      'مرداد',
      'شهریور',
      'مهر',
      'آبان',
      'آذر',
      'دی',
      'بهمن',
      'اسفند',
    ];
    return '${jalali.day} ${monthNames[jalali.month]} ${jalali.year}';
  }

  Future<void> _loadLatestAnalysisForPeriod(int periodDays) async {
    try {
      final latestAnalysis = await _storageService.getLatestAnalysisByPeriod(
        periodDays,
      );
      SafeSetState.call(this, () {
        if (latestAnalysis != null) {
          _analysisResult = latestAnalysis.analysisResult;
          _analysisDate = latestAnalysis.analysisDate;
          _errorMessage = null;
        } else {
          _analysisResult = null;
          _analysisDate = null;
          _errorMessage = null;
        }
      });
    } catch (e) {
      // در صورت خطا، فقط لاگ می‌کنیم و ادامه می‌دهیم
      if (mounted) {
        SafeSetState.call(this, () {
          _analysisResult = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: isDark ? context.backgroundColor : Colors.transparent,
        elevation: 0,
        title: Text(
          'تحلیل پیشرفت',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: isDark ? AppTheme.goldColor : context.textColor,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              LucideIcons.history,
              color: isDark ? AppTheme.goldColor : context.textColor,
              size: 22.sp,
            ),
            tooltip: 'مشاهده تحلیل‌های گذشته',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => const ProgressAnalysisHistoryScreen(),
                ),
              );
            },
          ),
          SizedBox(width: 8.w),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 24.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_usageStats != null) ...[
                ProgressUsageBanner(stats: _usageStats!),
                const SizedBox(height: 14),
              ],
              _buildPeriodSelector(isDark),
              const SizedBox(height: 16),
              if (_isAnalyzing) _buildLoadingState(),
              if (!_isAnalyzing &&
                  _analysisResult == null &&
                  _errorMessage == null)
                _buildEmptyState(),
              if (!_isAnalyzing && _analysisResult != null)
                _buildAnalysisResult(isDark),
              if (!_isAnalyzing && _errorMessage != null) _buildErrorState(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPeriodSelector(bool isDark) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GymSegmentedControl<int>(
          selected: _selectedDays,
          onChanged: _onPeriodChanged,
          options: const [
            GymSegmentOption<int>(value: 7, label: '۷ روز'),
            GymSegmentOption<int>(value: 30, label: '۳۰ روز'),
            GymSegmentOption<int>(value: 90, label: '۹۰ روز'),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: _isAnalyzing ? null : _startAnalysis,
            style: FilledButton.styleFrom(
              backgroundColor: t.accent,
              foregroundColor: t.onAccent,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: GymTypography.control,
            ),
            icon: _isAnalyzing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: t.onAccent,
                    ),
                  )
                : const Icon(LucideIcons.sparkles, size: 18),
            label: const Text('شروع تحلیل پیشرفت'),
          ),
        ),
      ],
    );
  }

  void _onPeriodChanged(int days) {
    SafeSetState.call(this, () {
      _selectedDays = days;
    });
    _loadLatestAnalysisForPeriod(days);
  }

  Widget _buildEmptyState() {
    return ProgressAnalysisCard(
      child: const ProgressEmptyState(
        icon: LucideIcons.chartLine,
        title: 'آماده تحلیل پیشرفت',
        subtitle:
            'بازه زمانی را انتخاب کنید و دکمه «شروع تحلیل پیشرفت» را بزنید تا گزارش شخصی شما ساخته شود.',
      ),
    );
  }

  Widget _buildLoadingState() {
    final t = context.tokens;
    return ProgressAnalysisCard(
      child: Column(
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: t.accent,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'در حال تحلیل پیشرفت...',
            style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            'لطفاً چند لحظه صبر کنید. داده‌های تمرین و تغذیه شما در حال بررسی است.',
            textAlign: TextAlign.center,
            style: GymTypography.meta.copyWith(color: t.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalysisResult(bool isDark) {
    final t = context.tokens;
    return ProgressAnalysisCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AiHubIconBadge(
                icon: LucideIcons.check,
                gradientColors: aiHubAccentGradient(t.accent),
                size: 40,
                iconSize: 18,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'نتیجهٔ تحلیل',
                      style: GymTypography.heading.copyWith(color: t.textPrimary),
                    ),
                    if (_analysisDate != null)
                      Text(
                        '${_getPeriodLabel()} • ${_formatPersianDate(_analysisDate!)}',
                        style: GymTypography.meta.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnalysisResultDisplay(content: _analysisResult ?? ''),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _startAnalysis,
              icon: const Icon(LucideIcons.refreshCw, size: 17),
              label: const Text('تحلیل مجدد'),
              style: OutlinedButton.styleFrom(
                foregroundColor: t.inkAccent,
                side: BorderSide(color: t.accentBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: GymTypography.control,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return ProgressAnalysisCard(
      accent: Colors.red,
      child: Column(
        children: [
          AiHubIconBadge(
            icon: LucideIcons.alertCircle,
            gradientColors: aiHubAccentGradient(Colors.red.shade600),
            size: 48.w,
            iconSize: 22.sp,
          ),
          SizedBox(height: 14.h),
          Text(
            'خطا در تحلیل',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 16.sp,
              fontWeight: FontWeight.w800,
              color: Colors.red.shade700,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            _errorMessage ?? 'خطای نامشخص',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13.sp,
              height: 1.45,
              color: context.textColor,
            ),
          ),
          SizedBox(height: 14.h),
          ProgressGradientButton(
            label: 'تلاش مجدد',
            icon: LucideIcons.refreshCw,
            accent: Colors.red.shade600,
            onPressed: _startAnalysis,
          ),
        ],
      ),
    );
  }

  Future<void> _startAnalysis() async {
    // جلوگیری از شروع چند تحلیل همزمان
    if (_isAnalyzing) {
      return;
    }

    // بررسی محدودیت قبل از شروع
    final limitCheck = await _analysisService.checkLimit();
    if (!mounted) return;
    if (!limitCheck.canUse) {
      final purchased = await showCoachPlanPurchaseSheet(
        context,
        currentPlan: CoachSubscriptionPlan.free,
        openProgramBuilderOnSuccess: false,
      );
      if (purchased == true && mounted) {
        await _loadUsageStats();
      }
      return;
    }

    SafeSetState.call(this, () {
      _isAnalyzing = true;
      _analysisResult = null;
      _analysisDate = null;
      _errorMessage = null;
    });

    try {
      final result = await _analysisService.analyzeProgress(
        days: _selectedDays,
      );

      SafeSetState.call(this, () {
        _isAnalyzing = false;
        _analysisResult = result.analysisResult;
        _analysisDate = result.analysisDate;
      });

      // به‌روزرسانی آمار استفاده
      await _loadUsageStats();
    } catch (e) {
      SafeSetState.call(this, () {
        _isAnalyzing = false;
        if (e.toString().contains('محدودیت')) {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          showCoachPlanPurchaseSheet(
            context,
            currentPlan: CoachSubscriptionPlan.free,
            openProgramBuilderOnSuccess: false,
          );
        } else {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        }
      });
    }
  }
}
