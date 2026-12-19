import 'package:flutter/material.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/trainer_dashboard/widgets/trainer_template_editor_sheet.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Zero-N+1 unified Orders & Student Requests Triage Desk (Niventa-inspired).
class TrainerRequestsTab extends StatefulWidget {
  const TrainerRequestsTab({
    super.key,
    this.onOpenClient360,
    this.onDataChanged,
    this.refreshToken = 0,
  });

  final void Function(String athleteId, String athleteName)? onOpenClient360;
  final VoidCallback? onDataChanged;
  final int refreshToken;

  @override
  State<TrainerRequestsTab> createState() => _TrainerRequestsTabState();
}

class _TrainerRequestsTabState extends State<TrainerRequestsTab> {
  bool _loading = true;
  String? _error;
  String _filter = 'pending';
  TrainerOrderDeskResponse? _data;
  final Set<String> _busyIds = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TrainerRequestsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      _load();
    }
  }

  Future<void> _load() async {
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });
    try {
      final res = await TrainerConsoleService.instance.getOrdersDesk(
        filter: _filter == 'client_requests' ? 'all' : _filter,
      );
      SafeSetState.call(this, () {
        _data = res;
        _loading = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _error = 'خطا در دریافت کارتابل سفارش‌ها';
        _loading = false;
      });
    }
  }

  void _openBuilder({
    required TrainerOrderDeskItem order,
    required bool isDiet,
  }) {
    Navigator.of(context)
        .pushNamed(
          isDiet ? '/meal-plan-builder' : '/workout-program-builder',
          arguments: <String, dynamic>{
            if (isDiet)
              'planId': order.mealPlanId
            else
              'programId': order.workoutProgramId,
            'targetUserId': order.userId,
            'targetUserName': order.athlete.displayName,
            'subscriptionId': order.id,
          },
        )
        .then((_) {
          _load();
          widget.onDataChanged?.call();
        });
  }

  Future<void> _respondClientRequest(
    TrainerPendingClientRequest req, {
    required bool accept,
  }) async {
    if (_busyIds.contains(req.id)) return;
    if (!accept) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text(
              'رد درخواست شاگردی',
              style: TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            content: Text(
              'آیا از رد درخواست شاگردی ${req.athlete.displayName} مطمئن هستید؟',
              style: const TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('انصراف'),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                child: const Text('بله، رد کن'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    SafeSetState.call(this, () => _busyIds.add(req.id));
    try {
      await TrainerConsoleService.instance.respondToClientRequest(
        req.athlete.id,
        accept: accept,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept
                ? '${req.athlete.displayName} به شاگردان شما اضافه شد'
                : 'درخواست شاگردی رد شد',
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      await _load();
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
      SafeSetState.call(this, () => _busyIds.remove(req.id));
    }
  }

  Future<void> _assignTemplateForOrder(TrainerOrderDeskItem order) async {
    final assigned = await TrainerAssignTemplateSheet.showForClient(
      context,
      athleteId: order.userId,
      athleteName: order.athlete.displayName,
      preferredKind: order.serviceType == 'diet' ? 'meal' : 'workout',
      subscriptionId: order.id,
    );
    if (assigned == true && mounted) {
      await _load();
      widget.onDataChanged?.call();
    }
  }

  void _openChat(TrainerAthleteBrief athlete) {
    Navigator.of(context).pushNamed(
      '/chat',
      arguments: <String, dynamic>{
        'otherUserId': athlete.id,
        'otherUserName': athlete.displayName,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final counts = _data?.counts ?? const <String, int>{};
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 1100 ? 24.0 : 14.0;
    final totalPending = (counts['pending'] ?? 0) + (counts['client_requests'] ?? 0);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
        children: [
          TrainerModuleHero(
            title: 'کارتابل سفارش‌ها و درخواست‌ها',
            subtitle:
                'پیگیری یکپارچه برنامه‌های در انتظار تحویل، مهلت ویرایش و درخواست‌های شاگردی',
            icon: LucideIcons.inbox,
            badgeLabel: totalPending > 0
                ? '${TrainerConsoleFormat.count(totalPending)} در انتظار'
                : 'به‌روز',
            badgeTone: (counts['urgent'] ?? 0) > 0
                ? TrainerTone.danger
                : (totalPending > 0 ? TrainerTone.warning : TrainerTone.success),
            onRefresh: _load,
          ),
          const SizedBox(height: 14),
          TrainerFilterStrip(
            selected: _filter,
            onSelected: (val) {
              if (_filter == val) return;
              SafeSetState.call(this, () => _filter = val);
              _load();
            },
            options: [
              TrainerFilterOption(
                value: 'pending',
                label: 'در انتظار تحویل',
                count: counts['pending'] ?? 0,
                tone: TrainerTone.warning,
              ),
              TrainerFilterOption(
                value: 'urgent',
                label: 'فوری / تأخیردار',
                count: counts['urgent'] ?? 0,
                tone: TrainerTone.danger,
              ),
              TrainerFilterOption(
                value: 'client_requests',
                label: 'درخواست شاگردی',
                count: counts['client_requests'] ?? 0,
                tone: TrainerTone.info,
              ),
              TrainerFilterOption(
                value: 'editable',
                label: 'قابل ویرایش',
                count: counts['editable'] ?? 0,
                tone: TrainerTone.violet,
              ),
              TrainerFilterOption(
                value: 'completed',
                label: 'تحویل‌شده',
                count: counts['completed'] ?? 0,
                tone: TrainerTone.success,
              ),
              TrainerFilterOption(
                value: 'all',
                label: 'همه سفارش‌ها',
                count: counts['all'] ?? 0,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_error != null && _data != null) ...[
            TrainerErrorPanel(message: _error!, onRetry: _load),
            const SizedBox(height: 12),
          ],
          if (_loading && _data == null)
            const Column(
              children: [
                TrainerSkeletonBox(height: 132, radius: 16),
                SizedBox(height: 10),
                TrainerSkeletonBox(height: 132, radius: 16),
              ],
            )
          else if (_error != null && _data == null)
            TrainerErrorPanel(message: _error!, onRetry: _load)
          else ...[
            if ((_filter == 'client_requests' ||
                    _filter == 'pending' ||
                    _filter == 'all') &&
                (_data?.clientRequests.isNotEmpty ?? false)) ...[
              const TrainerSectionHeader(
                title: 'درخواست‌های شاگردی جدید',
                icon: LucideIcons.userPlus,
              ),
              const SizedBox(height: 10),
              for (final req in _data!.clientRequests) ...[
                _ClientRequestCard(
                  request: req,
                  busy: _busyIds.contains(req.id),
                  onAccept: () => _respondClientRequest(req, accept: true),
                  onReject: () => _respondClientRequest(req, accept: false),
                  onOpenChat: () => _openChat(req.athlete),
                  onOpenClient: widget.onOpenClient360 == null
                      ? null
                      : () => widget.onOpenClient360!(
                            req.athlete.id,
                            req.athlete.displayName,
                          ),
                ),
                const SizedBox(height: 10),
              ],
              if (_filter != 'client_requests') const SizedBox(height: 10),
            ],
            if (_filter == 'client_requests') ...[
              if (_data?.clientRequests.isEmpty ?? true)
                const TrainerEmptyPanel(
                  icon: LucideIcons.userCheck,
                  title: 'درخواست شاگردی در انتظاری وجود ندارد',
                  subtitle:
                      'وقتی ورزشکار جدیدی درخواست همکاری با شما ثبت کند، اینجا نمایش داده می‌شود.',
                ),
            ] else ...[
              if (_data?.orders.isEmpty ?? true)
                const TrainerEmptyPanel(
                  icon: LucideIcons.checkCheck,
                  title: 'سفارشی در این دسته وجود ندارد',
                  subtitle:
                      'فیلتر دیگری را انتخاب کنید یا منتظر ثبت سفارش جدید شاگردان باشید.',
                )
              else
                for (final order in _data!.orders) ...[
                  _OrderDeskCard(
                    order: order,
                    onOpenWorkout: () => _openBuilder(order: order, isDiet: false),
                    onOpenDiet: () => _openBuilder(order: order, isDiet: true),
                    onAssignTemplate: () => _assignTemplateForOrder(order),
                    onOpenChat: () => _openChat(order.athlete),
                    onOpenClient: widget.onOpenClient360 == null
                        ? null
                        : () => widget.onOpenClient360!(
                              order.athlete.id,
                              order.athlete.displayName,
                            ),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ],
        ],
      ),
    );
  }
}

class _ClientRequestCard extends StatelessWidget {
  const _ClientRequestCard({
    required this.request,
    required this.busy,
    required this.onAccept,
    required this.onReject,
    required this.onOpenChat,
    this.onOpenClient,
  });

  final TrainerPendingClientRequest request;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback onOpenChat;
  final VoidCallback? onOpenClient;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return TrainerPanel(
      borderColor: p.tone(TrainerTone.info).border,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                onTap: onOpenClient,
                borderRadius: BorderRadius.circular(99),
                child: TrainerAvatar(
                  name: request.athlete.displayName,
                  imageUrl: request.athlete.avatarUrl,
                  size: 42,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: onOpenClient,
                  borderRadius: BorderRadius.circular(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.athlete.displayName,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'درخواست شاگردی · ${TrainerConsoleFormat.relativeTime(request.createdAt)}',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'گفتگو قبل از تأیید',
                onPressed: onOpenChat,
                icon: Icon(LucideIcons.messageCircle, size: 18, color: p.accent),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: busy ? null : onAccept,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.tone(TrainerTone.success).fg,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(LucideIcons.check, size: 15),
                  label: const Text(
                    'تأیید شاگردی',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: busy ? null : onReject,
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.tone(TrainerTone.danger).fg,
                  side: BorderSide(color: p.tone(TrainerTone.danger).border),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'رد',
                  style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
                ),
              ),
              if (onOpenClient != null) ...[
                const SizedBox(width: 6),
                OutlinedButton(
                  onPressed: onOpenClient,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.textPrimary,
                    side: BorderSide(color: p.border),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'پرونده',
                    style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _OrderDeskCard extends StatelessWidget {
  const _OrderDeskCard({
    required this.order,
    required this.onOpenWorkout,
    required this.onOpenDiet,
    required this.onAssignTemplate,
    required this.onOpenChat,
    this.onOpenClient,
  });

  final TrainerOrderDeskItem order;
  final VoidCallback onOpenWorkout;
  final VoidCallback onOpenDiet;
  final VoidCallback onAssignTemplate;
  final VoidCallback onOpenChat;
  final VoidCallback? onOpenClient;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final isPackage = order.serviceType == 'package';
    final isDietOnly = order.serviceType == 'diet';
    final isConsulting = order.serviceType == 'consulting';

    final (String statusLabel, TrainerTone statusTone) = order.isDelayed
        ? ('تأخیر ${TrainerConsoleFormat.count(order.waitDays)} روزه', TrainerTone.danger)
        : order.programStatus == 'completed'
            ? (order.canEdit && order.editHoursLeft > 0
                ? 'تحویل‌شده (ویرایش تا ${TrainerConsoleFormat.count(order.editHoursLeft)} ساعت)'
                : 'تحویل و قفل‌شده',
                TrainerTone.success)
            : ('در انتظار ارسال برنامه', TrainerTone.warning);

    return TrainerPanel(
      borderColor: order.isDelayed ? p.tone(TrainerTone.danger).border : p.border,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                onTap: onOpenClient,
                borderRadius: BorderRadius.circular(99),
                child: TrainerAvatar(
                  name: order.athlete.displayName,
                  imageUrl: order.athlete.avatarUrl,
                  size: 42,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: onOpenClient,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.athlete.displayName,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${TrainerConsoleFormat.serviceLabel(order.serviceType)} · سهم شما: ${TrainerConsoleFormat.tomanFromRial(order.trainerAmountRial)}',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
                          color: p.textSecondary,
                          fontFeatures: TrainerConsoleFormat.tabularFigures,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'گفتگو با شاگرد',
                onPressed: onOpenChat,
                icon: Icon(LucideIcons.messageCircle, size: 18, color: p.accent),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              TrainerStatusPill(
                label: statusLabel,
                tone: statusTone,
                compact: true,
              ),
              TrainerStatusPill(
                label: 'ثبت: ${TrainerConsoleFormat.jalaliDate(order.createdAt)}',
                tone: TrainerTone.neutral,
                compact: true,
              ),
              if (order.daysToExpiry > 0)
                TrainerStatusPill(
                  label:
                      'اعتبار: ${TrainerConsoleFormat.count(order.daysToExpiry)} روز',
                  tone: order.daysToExpiry <= 7
                      ? TrainerTone.danger
                      : TrainerTone.info,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (!order.canEdit && order.programSentAt != null)
            DecoratedBox(
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.borderSubtle),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                child: Row(
                  children: [
                    Icon(LucideIcons.lock, size: 14, color: p.textTertiary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'مهلت ویرایش برنامه به پایان رسیده است. برای هماهنگی از چت استفاده کنید.',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                    if (onOpenClient != null) ...[
                      const SizedBox(width: 6),
                      TextButton(
                        onPressed: onOpenClient,
                        style: TextButton.styleFrom(
                          foregroundColor: p.accent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'پرونده',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else if (isConsulting)
            FilledButton.icon(
              onPressed: onOpenChat,
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(LucideIcons.messageSquare, size: 15),
              label: const Text(
                'شروع جلسه مشاوره در چت',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (!isDietOnly)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onOpenWorkout,
                          style: FilledButton.styleFrom(
                            backgroundColor: p.accent,
                            foregroundColor: p.onAccent,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: Icon(
                            order.workoutProgramId != null
                                ? LucideIcons.pencil
                                : LucideIcons.dumbbell,
                            size: 15,
                          ),
                          label: Text(
                            order.workoutProgramId != null
                                ? 'ویرایش تمرینی'
                                : 'ساخت تمرینی',
                            style: const TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    if (isPackage) const SizedBox(width: 8),
                    if (isDietOnly || isPackage)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onOpenDiet,
                          style: FilledButton.styleFrom(
                            backgroundColor: p.tone(TrainerTone.success).bg,
                            foregroundColor: p.tone(TrainerTone.success).fg,
                            elevation: 0,
                            side: BorderSide(
                              color: p.tone(TrainerTone.success).border,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: Icon(
                            order.mealPlanId != null
                                ? LucideIcons.pencil
                                : LucideIcons.utensils,
                            size: 15,
                          ),
                          label: Text(
                            order.mealPlanId != null
                                ? 'ویرایش غذایی'
                                : 'ساخت غذایی',
                            style: const TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (order.programStatus != 'completed') ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: onAssignTemplate,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.tone(TrainerTone.violet).fg,
                      side: BorderSide(color: p.tone(TrainerTone.violet).border),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(LucideIcons.copyCheck, size: 15),
                    label: const Text(
                      'تخصیص یک‌کلیکی از قالب آماده',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
