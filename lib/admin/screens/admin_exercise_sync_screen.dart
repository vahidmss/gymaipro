import 'package:flutter/material.dart';
import 'package:gymaipro/admin/services/exercise_sync_service.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// صفحه همگام‌سازی تمرین‌ها از وردپرس به سرور مرکزی جیم‌آی.
class AdminExerciseSyncScreen extends StatefulWidget {
  const AdminExerciseSyncScreen({super.key});

  @override
  State<AdminExerciseSyncScreen> createState() =>
      _AdminExerciseSyncScreenState();
}

class _AdminExerciseSyncScreenState extends State<AdminExerciseSyncScreen> {
  final ExerciseSyncService _syncService = ExerciseSyncService();
  bool _isLoading = false;
  bool _cancelRequested = false;
  double _progress = 0;
  bool _isLoadingCounts = true;
  int _wordpressCount = 0;
  int _backendCount = 0;
  String? _lastSyncMessage;
  SyncResult? _lastSyncResult;

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    setState(() => _isLoadingCounts = true);
    try {
      final wpCount = await _syncService.getWordPressExerciseCount();
      final sbCount = await _syncService.getGymBackendExerciseCount();
      if (!mounted) return;
      setState(() {
        _wordpressCount = wpCount;
        _backendCount = sbCount;
        _isLoadingCounts = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingCounts = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(GymErrorCopy.from(e)),
          backgroundColor: context.tokens.danger.fg,
        ),
      );
    }
  }

  Future<void> _syncExercises() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _cancelRequested = false;
      _progress = 0;
      _lastSyncMessage = 'در حال دریافت لیست تمرین‌ها از وردپرس...';
      _lastSyncResult = null;
    });

    try {
      final result = await _syncService.syncExercises(
        isCancelled: () => _cancelRequested || !mounted,
        onProgress: (current, total, exerciseName) {
          if (mounted) {
            setState(() {
              _progress = total > 0 ? (current / total).clamp(0.0, 1.0) : 0;
              _lastSyncMessage =
                  'در حال همگام‌سازی: $exerciseName (${GymNumbers.ratio(current, total)})';
            });
          }
        },
      );

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _cancelRequested = false;
        _lastSyncResult = result;
        _lastSyncMessage = result.message;
      });

      await _loadCounts();

      if (mounted) {
        final t = context.tokens;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor: result.success ? t.success.fg : t.warning.fg,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } on Object catch (e) {
      if (!mounted) return;
      final friendly = GymErrorCopy.from(e);
      setState(() {
        _isLoading = false;
        _cancelRequested = false;
        _lastSyncMessage = friendly;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendly),
          backgroundColor: context.tokens.danger.fg,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return PopScope(
      canPop: !_isLoading,
      child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.refreshCw, color: t.inkAccent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'همگام‌سازی تمرین‌ها',
                  style: GymTypography.heading.copyWith(color: t.textPrimary),
                ),
              ),
              IconButton(
                tooltip: 'به‌روزرسانی آمار',
                onPressed: _isLoadingCounts ? null : _loadCounts,
                icon: Icon(
                  LucideIcons.rotateCw,
                  size: 18,
                  color: t.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'انتقال و به‌روزرسانی بانک حرکات از وردپرس به سرور مرکزی. پس از همگام‌سازی، اپلیکیشن داده‌ها را مستقیماً از سرور مرکزی می‌خواند.',
            style: GymTypography.meta.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: 16),
          if (_isLoadingCounts)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: t.accent,
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: _buildCountCard(
                    t: t,
                    title: 'منبع وردپرس',
                    count: _wordpressCount,
                    icon: LucideIcons.globe,
                    color: t.info.fg,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildCountCard(
                    t: t,
                    title: 'سرور مرکزی',
                    count: _backendCount,
                    icon: LucideIcons.database,
                    color: t.inkAccent,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _isLoading ? null : _syncExercises,
                    icon: _isLoading
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: t.onAccent,
                            ),
                          )
                        : const Icon(LucideIcons.refreshCw, size: 18),
                    label: Text(
                      _isLoading ? 'در حال همگام‌سازی...' : 'شروع همگام‌سازی',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: t.accent,
                      foregroundColor: t.onAccent,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: GymTypography.control,
                    ),
                  ),
                ),
              ),
              if (_isLoading) ...[
                const SizedBox(width: 10),
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: _cancelRequested
                        ? null
                        : () => setState(() => _cancelRequested = true),
                    child: Text(_cancelRequested ? 'در حال توقف...' : 'توقف'),
                  ),
                ),
              ],
            ],
          ),
          if (_isLoading) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: _progress > 0 ? _progress : null,
              color: t.accent,
              minHeight: 6,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
          if (_lastSyncMessage != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: t.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _isLoading
                            ? LucideIcons.loader
                            : (_lastSyncResult?.success ?? false
                                ? LucideIcons.circleCheck
                                : LucideIcons.circleAlert),
                        color: _isLoading
                            ? t.inkAccent
                            : (_lastSyncResult?.success ?? false
                                ? t.success.fg
                                : t.warning.fg),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isLoading ? 'در حال همگام‌سازی...' : 'نتیجه همگام‌سازی',
                        style: GymTypography.bodyStrong.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _lastSyncMessage!,
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
                  ),
                  if (_lastSyncResult != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'موفق: ${GymNumbers.integer(_lastSyncResult!.syncedCount)}'
                      '${_lastSyncResult!.failedCount > 0 ? '  •  ناموفق: ${GymNumbers.integer(_lastSyncResult!.failedCount)}' : ''}',
                      style: GymTypography.metaStrong.copyWith(
                        color: _lastSyncResult!.failedCount > 0
                            ? t.warning.fg
                            : t.success.fg,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.info.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: t.info.border),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.info, color: t.info.fg, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'این عملیات بسته به حجم حرکات ممکن است چند دقیقه زمان ببرد.',
                    style: GymTypography.meta.copyWith(color: t.info.fg),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildCountCard({
    required GymTokens t,
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            title,
            style: GymTypography.meta.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            GymNumbers.integer(count),
            style: GymTypography.metric.copyWith(color: t.textPrimary),
          ),
          Text(
            'تمرین',
            style: GymTypography.meta.copyWith(color: t.textTertiary),
          ),
        ],
      ),
    );
  }
}
