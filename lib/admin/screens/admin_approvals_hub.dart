import 'dart:async';
import 'package:flutter/material.dart';
import 'package:gymaipro/admin/console/admin_safety_dialogs.dart';
import 'package:gymaipro/admin/models/admin_console_models.dart';
import 'package:gymaipro/admin/screens/admin_certificates_screen.dart';
import 'package:gymaipro/admin/screens/admin_images_screen.dart';
import 'package:gymaipro/admin/screens/admin_programs_screen.dart';
import 'package:gymaipro/admin/services/admin_console_service.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Unified Marketplace Approvals & Content Moderation Hub:
/// 0 = Certificates, 1 = Custom Exercises (NEW), 2 = Channels & Reviews (NEW), 3 = Programs & Media.
class AdminApprovalsHub extends StatefulWidget {
  const AdminApprovalsHub({
    super.key,
    this.initialSubTab = 0,
    this.tabRequestSeq = 0,
    this.onDataChanged,
  });

  final int initialSubTab;
  final int tabRequestSeq;
  final VoidCallback? onDataChanged;

  @override
  State<AdminApprovalsHub> createState() => _AdminApprovalsHubState();
}

class _AdminApprovalsHubState extends State<AdminApprovalsHub>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialSubTab.clamp(0, 3),
    );
  }

  @override
  void didUpdateWidget(covariant AdminApprovalsHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubTab != oldWidget.initialSubTab ||
        widget.tabRequestSeq != oldWidget.tabRequestSeq) {
      _tabController.animateTo(widget.initialSubTab.clamp(0, 3));
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(bottom: BorderSide(color: p.border)),
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: p.accent,
            unselectedLabelColor: p.textSecondary,
            indicatorColor: p.accent,
            labelStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
            unselectedLabelStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
            tabs: const [
              Tab(text: 'مدارک مربیان'),
              Tab(text: 'حرکات اختصاصی'),
              Tab(text: 'کانال‌ها و نظرات'),
              Tab(text: 'برنامه‌ها و رسانه'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              AdminCertificatesScreen(onDataChanged: widget.onDataChanged),
              _CustomExercisesModerationTab(onChanged: widget.onDataChanged),
              _ChannelsAndReviewsModerationTab(onChanged: widget.onDataChanged),
              const _ProgramsAndMediaCombinedTab(),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomExercisesModerationTab extends StatefulWidget {
  const _CustomExercisesModerationTab({this.onChanged});

  final VoidCallback? onChanged;

  @override
  State<_CustomExercisesModerationTab> createState() =>
      _CustomExercisesModerationTabState();
}

class _CustomExercisesModerationTabState
    extends State<_CustomExercisesModerationTab> {
  bool _loading = true;
  String? _error;
  String _status = 'pending';
  AdminCustomExercisesResponse? _data;
  final Set<String> _busyIds = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });
    try {
      final res = await AdminConsoleService.instance.listCustomExercises(
        status: _status,
      );
      SafeSetState.call(this, () {
        _data = res;
        _loading = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _error = 'خطا در بارگذاری حرکات اختصاصی مربیان';
        _loading = false;
      });
    }
  }

  Future<void> _approve(AdminCustomExerciseItem item) async {
    if (_busyIds.contains(item.id)) return;
    SafeSetState.call(this, () => _busyIds.add(item.id));
    try {
      await AdminConsoleService.instance.reviewCustomExercise(
        docId: item.id,
        decision: 'approved',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حرکت «${item.name}» تأیید شد')),
      );
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(GymErrorCopy.from(e))),
      );
    } finally {
      SafeSetState.call(this, () => _busyIds.remove(item.id));
    }
  }

  Future<void> _reject(AdminCustomExerciseItem item) async {
    if (_busyIds.contains(item.id)) return;
    final reason = await showAdminReasonDialog(
      context,
      title: 'رد حرکت اختصاصی «${item.name}»',
      description:
          'دلیل رد این حرکت در گزارش ممیزی ثبت و برای اصلاح به مربی نمایش داده می‌شود.',
      confirmLabel: 'رد حرکت',
      destructive: true,
    );
    if (reason == null || !mounted) return;

    SafeSetState.call(this, () => _busyIds.add(item.id));
    try {
      await AdminConsoleService.instance.reviewCustomExercise(
        docId: item.id,
        decision: 'rejected',
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حرکت رد و در ممیزی ثبت شد')),
      );
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(GymErrorCopy.from(e))),
      );
    } finally {
      SafeSetState.call(this, () => _busyIds.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final counts = _data?.counts ?? const <String, int>{};
    final items = _data?.items ?? const <AdminCustomExerciseItem>[];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          TrainerFilterStrip(
            selected: _status,
            onSelected: (v) {
              SafeSetState.call(this, () => _status = v);
              _load();
            },
            options: [
              TrainerFilterOption(
                value: 'pending',
                label: 'در انتظار تأیید',
                count: counts['pending'] ?? 0,
                tone: TrainerTone.warning,
              ),
              TrainerFilterOption(
                value: 'approved',
                label: 'تأییدشده',
                count: counts['approved'] ?? 0,
                tone: TrainerTone.success,
              ),
              TrainerFilterOption(
                value: 'rejected',
                label: 'ردشده',
                count: counts['rejected'] ?? 0,
                tone: TrainerTone.danger,
              ),
              TrainerFilterOption(
                value: 'all',
                label: 'همه',
                count: counts['all'] ?? 0,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading && _data == null)
            const Column(
              children: [
                TrainerSkeletonBox(height: 120, radius: 14),
                SizedBox(height: 10),
                TrainerSkeletonBox(height: 120, radius: 14),
              ],
            )
          else if (_error != null && _data == null)
            TrainerErrorPanel(message: _error!, onRetry: _load)
          else if (items.isEmpty)
            const TrainerEmptyPanel(
              icon: LucideIcons.dumbbell,
              title: 'حرکت اختصاصی در این دسته وجود ندارد',
              subtitle: 'حرکات جدید ارسال‌شده توسط مربیان برای بررسی اینجا نمایش داده می‌شوند.',
            )
          else
            for (final item in items) ...[
              TrainerPanel(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        TrainerAvatar(
                          name: item.trainer.displayName,
                          imageUrl: item.trainer.avatarUrl,
                          size: 38,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                              Text(
                                'مربی: ${item.trainer.displayName} · ${TrainerConsoleFormat.relativeTime(item.updatedAt)}',
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 11.5,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TrainerStatusPill(
                          label: item.reviewStatus == 'approved'
                              ? 'تأییدشده'
                              : (item.reviewStatus == 'rejected'
                                  ? 'ردشده'
                                  : 'در انتظار'),
                          tone: item.reviewStatus == 'approved'
                              ? TrainerTone.success
                              : (item.reviewStatus == 'rejected'
                                  ? TrainerTone.danger
                                  : TrainerTone.warning),
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (item.mainMuscle.isNotEmpty)
                          TrainerStatusPill(
                            label: item.mainMuscle,
                            tone: TrainerTone.brand,
                            compact: true,
                          ),
                        if (item.difficulty.isNotEmpty)
                          TrainerStatusPill(
                            label: item.difficulty,
                            tone: TrainerTone.info,
                            compact: true,
                          ),
                        if (item.equipment.isNotEmpty)
                          TrainerStatusPill(
                            label: item.equipment,
                            tone: TrainerTone.neutral,
                            compact: true,
                          ),
                        if (item.isPublic)
                          const TrainerStatusPill(
                            label: 'درخواست انتشار عمومی',
                            tone: TrainerTone.violet,
                            compact: true,
                          ),
                      ],
                    ),
                    if (item.description.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        item.description,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12,
                          color: p.textSecondary,
                          height: 1.45,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (item.rejectionReason != null &&
                        item.rejectionReason!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'دلیل رد: ${item.rejectionReason!}',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
                          color: p.tone(TrainerTone.danger).fg,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busyIds.contains(item.id)
                                ? null
                                : () => _approve(item),
                            style: FilledButton.styleFrom(
                              backgroundColor: p.tone(TrainerTone.success).fg,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(LucideIcons.check, size: 15),
                            label: const Text(
                              'تأیید و انتشار',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busyIds.contains(item.id)
                                ? null
                                : () => _reject(item),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: p.tone(TrainerTone.danger).fg,
                              side: BorderSide(
                                color: p.tone(TrainerTone.danger).border,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(LucideIcons.x, size: 15),
                            label: const Text(
                              'رد با ذکر دلیل',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _ChannelsAndReviewsModerationTab extends StatefulWidget {
  const _ChannelsAndReviewsModerationTab({this.onChanged});

  final VoidCallback? onChanged;

  @override
  State<_ChannelsAndReviewsModerationTab> createState() =>
      _ChannelsAndReviewsModerationTabState();
}

class _ChannelsAndReviewsModerationTabState
    extends State<_ChannelsAndReviewsModerationTab> {
  final Set<String> _busyIds = <String>{};
  String _mode = 'channels'; // channels | posts | reviews
  bool _loading = true;
  String? _error;
  AdminChannelsResponse? _channelsData;
  List<AdminReviewItem> _reviews = <AdminReviewItem>[];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object?>([
        AdminConsoleService.instance.listChannels(),
        AdminConsoleService.instance.listReviews(),
      ]);
      SafeSetState.call(this, () {
        _channelsData = results[0] as AdminChannelsResponse?;
        _reviews = (results[1] as List<AdminReviewItem>?) ?? <AdminReviewItem>[];
        _loading = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _error = 'خطا در بارگذاری کانال‌ها و نظرات';
        _loading = false;
      });
    }
  }

  Future<void> _toggleChannel(AdminChannelItem ch) async {
    final lockKey = 'ch:${ch.id}';
    if (_busyIds.contains(lockKey)) return;
    final nextEnabled = !ch.isEnabled;
    final reason = await showAdminReasonDialog(
      context,
      title: nextEnabled ? 'فعال‌سازی کانال مربی' : 'غیرفعال‌سازی کانال مربی',
      description:
          'کانال متعلق به ${ch.trainer.displayName} ${nextEnabled ? 'مجدداً عمومی می‌شود' : 'از دید کاربران مخفی می‌شود'}.',
      confirmLabel: nextEnabled ? 'فعال‌سازی' : 'غیرفعال‌سازی',
      destructive: !nextEnabled,
    );
    if (reason == null || !mounted) return;
    SafeSetState.call(this, () => _busyIds.add(lockKey));
    try {
      await AdminConsoleService.instance.toggleChannel(
        docId: ch.id,
        enabled: nextEnabled,
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextEnabled ? 'کانال مربی فعال شد' : 'کانال مربی غیرفعال شد',
          ),
        ),
      );
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(GymErrorCopy.from(e))),
        );
      }
    } finally {
      SafeSetState.call(this, () => _busyIds.remove(lockKey));
    }
  }

  Future<void> _deletePost(AdminChannelPostItem post) async {
    final lockKey = 'post:${post.id}';
    if (_busyIds.contains(lockKey)) return;
    final reason = await showAdminReasonDialog(
      context,
      title: 'حذف پست کانال',
      description: 'پست ارسال‌شده توسط ${post.trainer.displayName} حذف دائمی می‌شود.',
      confirmLabel: 'حذف پست',
      destructive: true,
    );
    if (reason == null || !mounted) return;
    SafeSetState.call(this, () => _busyIds.add(lockKey));
    try {
      await AdminConsoleService.instance.deleteChannelPost(
        docId: post.id,
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('پست کانال حذف شد')),
      );
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(GymErrorCopy.from(e))),
        );
      }
    } finally {
      SafeSetState.call(this, () => _busyIds.remove(lockKey));
    }
  }

  Future<void> _deleteReview(AdminReviewItem rev) async {
    final lockKey = 'rev:${rev.id}';
    if (_busyIds.contains(lockKey)) return;
    final reason = await showAdminReasonDialog(
      context,
      title: 'حذف نظر شاگرد',
      description:
          'پس از حذف این نظر، میانگین امتیاز مربی (${rev.trainer.displayName}) به صورت خودکار بازمحاسبه می‌شود.',
      confirmLabel: 'حذف نظر',
      destructive: true,
    );
    if (reason == null || !mounted) return;
    SafeSetState.call(this, () => _busyIds.add(lockKey));
    try {
      await AdminConsoleService.instance.deleteReview(
        reviewId: rev.id,
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('نظر حذف و امتیاز مربی بازمحاسبه شد')),
      );
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(GymErrorCopy.from(e))),
        );
      }
    } finally {
      SafeSetState.call(this, () => _busyIds.remove(lockKey));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final channels = _channelsData?.channels ?? const <AdminChannelItem>[];
    final posts = _channelsData?.recentPosts ?? const <AdminChannelPostItem>[];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          TrainerFilterStrip(
            selected: _mode,
            onSelected: (v) => SafeSetState.call(this, () => _mode = v),
            options: [
              TrainerFilterOption(
                value: 'channels',
                label: 'کانال‌های مربیان',
                count: channels.length,
              ),
              TrainerFilterOption(
                value: 'posts',
                label: 'پست‌های اخیر کانال‌ها',
                count: posts.length,
                tone: TrainerTone.info,
              ),
              TrainerFilterOption(
                value: 'reviews',
                label: 'نظرات شاگردان',
                count: _reviews.length,
                tone: TrainerTone.warning,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading && _channelsData == null)
            const TrainerSkeletonBox(height: 140, radius: 14)
          else if (_error != null)
            TrainerErrorPanel(message: _error!, onRetry: _load)
          else if (_mode == 'channels') ...[
            if (channels.isEmpty)
              const TrainerEmptyPanel(
                icon: LucideIcons.radio,
                title: 'کانال مربی فعالی یافت نشد',
                subtitle: 'مربیان پس از ساخت کانال، اینجا مدیریت می‌شوند.',
              )
            else
              for (final ch in channels) ...[
                TrainerPanel(
                  padding: const EdgeInsets.all(13),
                  child: Row(
                    children: [
                      TrainerAvatar(
                        name: ch.trainer.displayName,
                        imageUrl: ch.trainer.avatarUrl,
                        size: 40,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ch.trainer.displayName,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              '${TrainerConsoleFormat.count(ch.postCount)} پست · بروزرسانی ${TrainerConsoleFormat.relativeTime(ch.updatedAt)}',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 11.5,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TrainerStatusPill(
                        label: ch.isEnabled ? 'فعال' : 'غیرفعال',
                        tone: ch.isEnabled
                            ? TrainerTone.success
                            : TrainerTone.danger,
                        compact: true,
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _toggleChannel(ch),
                        child: Text(
                          ch.isEnabled ? 'تعلیق' : 'فعال‌سازی',
                          style: const TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
          ] else if (_mode == 'posts') ...[
            if (posts.isEmpty)
              const TrainerEmptyPanel(
                icon: LucideIcons.messageSquare,
                title: 'پست اخیری در کانال‌ها وجود ندارد',
                subtitle: 'پست‌های مربیان برای نظارت محتوا اینجا نمایش داده می‌شوند.',
              )
            else
              for (final post in posts) ...[
                TrainerPanel(
                  padding: const EdgeInsets.all(13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${post.trainer.displayName} · ${TrainerConsoleFormat.relativeTime(post.createdAt)}',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              post.textContent.isEmpty
                                  ? '[محتوای رسانه‌ای: ${post.contentType}]'
                                  : post.textContent,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 12.5,
                                color: p.textSecondary,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'حذف پست',
                        onPressed: () => _deletePost(post),
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 17,
                          color: p.tone(TrainerTone.danger).fg,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
          ] else ...[
            if (_reviews.isEmpty)
              const TrainerEmptyPanel(
                icon: LucideIcons.star,
                title: 'نظری برای مربیان ثبت نشده است',
                subtitle: 'نظرات شاگردان برای کنترل اسپم اینجا لیست می‌شوند.',
              )
            else
              for (final rev in _reviews) ...[
                TrainerPanel(
                  padding: const EdgeInsets.all(13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '${rev.athlete.displayName} ← ${rev.trainer.displayName}',
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                TrainerStatusPill(
                                  label: TrainerConsoleFormat.count(rev.rating),
                                  icon: LucideIcons.star,
                                  tone: TrainerTone.brand,
                                  compact: true,
                                ),
                              ],
                            ),
                            if (rev.comment.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                rev.comment,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 12,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'حذف نظر',
                        onPressed: () => _deleteReview(rev),
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 17,
                          color: p.tone(TrainerTone.danger).fg,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
          ],
        ],
      ),
    );
  }
}

class _ProgramsAndMediaCombinedTab extends StatefulWidget {
  const _ProgramsAndMediaCombinedTab();

  @override
  State<_ProgramsAndMediaCombinedTab> createState() =>
      _ProgramsAndMediaCombinedTabState();
}

class _ProgramsAndMediaCombinedTabState
    extends State<_ProgramsAndMediaCombinedTab> {
  String _view = 'programs';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: TrainerFilterStrip(
            selected: _view,
            onSelected: (v) => SafeSetState.call(this, () => _view = v),
            options: const [
              TrainerFilterOption(value: 'programs', label: 'برنامه‌های تمرینی و غذایی'),
              TrainerFilterOption(value: 'media', label: 'گالری تصاویر آپلودشده', tone: TrainerTone.info),
            ],
          ),
        ),
        Expanded(
          child: _view == 'programs'
              ? const AdminProgramsScreen()
              : const AdminImagesScreen(),
        ),
      ],
    );
  }
}
