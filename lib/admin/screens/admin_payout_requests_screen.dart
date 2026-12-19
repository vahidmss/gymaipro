import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/admin/services/admin_console_service.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/payment/models/payout_request.dart';
import 'package:gymaipro/payment/services/payout_service.dart';
import 'package:gymaipro/profile/repositories/profile_repository.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/utils/version_utils.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// صفحه مدیریت درخواست‌های برداشت
class AdminPayoutRequestsScreen extends StatefulWidget {
  const AdminPayoutRequestsScreen({this.onDataChanged, super.key});

  final VoidCallback? onDataChanged;

  @override
  State<AdminPayoutRequestsScreen> createState() =>
      _AdminPayoutRequestsScreenState();
}

class _AdminPayoutRequestsScreenState extends State<AdminPayoutRequestsScreen> {
  final PayoutService _payoutService = PayoutService();
  final TextEditingController _searchController = TextEditingController();
  List<PayoutRequest> _requests = [];
  List<PayoutRequest> _filteredRequests = [];
  bool _isLoading = false;
  PayoutRequestStatus? _filterStatus;
  String? _selectedTrainerId;
  DateTime? _startDate;
  DateTime? _endDate;
  Map<String, Map<String, dynamic>> _trainerProfiles = {};
  final Set<String> _processingIds = <String>{};

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_filterRequests);
    _loadRequests();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTrainerProfiles() async {
    try {
      final trainerIds = _requests.map((r) => r.trainerId).toSet().toList();
      if (trainerIds.isEmpty) return;

      final profilesMap = await ProfileRepository.instance
          .fetchProfilesByIdsMap(
            trainerIds,
            columns: 'id, username, first_name, last_name',
          );
      if (!mounted) return;
      setState(() => _trainerProfiles = profilesMap);
    } catch (_) {
      // خطا در بارگذاری پروفایل‌ها نباید جریان اصلی را متوقف کند
    }
  }

  List<PayoutRequest> _computeFiltered(List<PayoutRequest> source) {
    final searchQuery = _searchController.text.toLowerCase().trim();
    return source.where((request) {
      if (_filterStatus != null && request.status != _filterStatus) {
        return false;
      }
      if (_selectedTrainerId != null &&
          request.trainerId != _selectedTrainerId) {
        return false;
      }
      if (_startDate != null && request.createdAt.isBefore(_startDate!)) {
        return false;
      }
      if (_endDate != null && request.createdAt.isAfter(_endDate!)) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        final trainer = _trainerProfiles[request.trainerId];
        final trainerName = trainer != null
            ? '${trainer['first_name'] ?? ''} ${trainer['last_name'] ?? ''} ${trainer['username'] ?? ''}'
                  .toLowerCase()
            : '';
        final cardNumber = request.maskedCardNumber.toLowerCase();
        final cardOwner = request.cardOwnerName.toLowerCase();
        if (!trainerName.contains(searchQuery) &&
            !cardNumber.contains(searchQuery) &&
            !cardOwner.contains(searchQuery)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  void _filterRequests() {
    if (!mounted) return;
    setState(() => _filteredRequests = _computeFiltered(_requests));
  }

  Future<void> _loadRequests() async {
    setState(() => _isLoading = true);
    try {
      final requests = await _payoutService.getAllPayoutRequests();
      if (mounted) {
        setState(() {
          _requests = requests;
          _filteredRequests = _computeFiltered(requests);
          _isLoading = false;
        });
        unawaited(_loadTrainerProfiles());
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(GymErrorCopy.from(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _approveRequest(PayoutRequest request) async {
    if (_processingIds.contains(request.id)) return;
    final penaltyController = TextEditingController();
    final reasonController = TextEditingController();
    final notesController = TextEditingController();
    bool hasPenalty = false;
    bool? result;
    int? penaltyAmount;
    String? penaltyReason;
    String? adminNotes;

    try {
      result = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('تایید درخواست برداشت'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('مبلغ درخواستی: ${request.formattedAmount}'),
                  SizedBox(height: 16.h),
                  CheckboxListTile(
                    value: hasPenalty,
                    onChanged: (value) {
                      setDialogState(() => hasPenalty = value ?? false);
                    },
                    title: const Text('اعمال جریمه'),
                  ),
                  if (hasPenalty) ...[
                    SizedBox(height: 8.h),
                    TextField(
                      controller: penaltyController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'مبلغ جریمه (تومان)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    SizedBox(height: 8.h),
                    TextField(
                      controller: reasonController,
                      decoration: const InputDecoration(
                        labelText: 'دلیل جریمه',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  SizedBox(height: 16.h),
                  TextField(
                    controller: notesController,
                    decoration: const InputDecoration(
                      labelText: 'یادداشت (اختیاری)',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('انصراف'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.goldColor,
                  foregroundColor: Colors.white,
                ),
                child: const Text('تایید'),
              ),
            ],
          ),
        ),
      );
      if (hasPenalty) {
        final normalizedPenalty =
            VersionUtils.normalizeDigits(penaltyController.text).trim();
        penaltyAmount = (int.tryParse(normalizedPenalty) ?? 0) * 10;
        penaltyReason = reasonController.text.trim();
      }
      if (notesController.text.trim().isNotEmpty) {
        adminNotes = notesController.text.trim();
      }
    } finally {
      penaltyController.dispose();
      reasonController.dispose();
      notesController.dispose();
    }

    if (!(result ?? false) || !mounted) return;
    if (hasPenalty &&
        (penaltyAmount == null ||
            penaltyAmount <= 0 ||
            penaltyAmount >= request.amount)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'مبلغ جریمه باید بزرگ‌تر از صفر و کمتر از مبلغ درخواستی باشد',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (hasPenalty && (penaltyReason == null || penaltyReason.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لطفاً دلیل اعمال جریمه را وارد کنید'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _processingIds.add(request.id));
    try {
      final approveResult = await _payoutService.approvePayoutRequest(
        requestId: request.id,
        penaltyAmount: penaltyAmount,
        penaltyReason: penaltyReason,
        adminNotes: adminNotes,
      );

      if (mounted) {
        if (approveResult['success'] == true) {
          unawaited(
            AdminConsoleService.instance.recordAudit(
              module: 'finance',
              action: 'payout_approved',
              severity: 'warning',
              summary: 'تأیید درخواست برداشت ${request.formattedAmount}',
              targetType: 'payout_request',
              targetId: request.id,
              reason: penaltyReason ?? adminNotes,
              afterState: {
                'amount_rial': request.amount,
                if (penaltyAmount != null) 'penalty_rial': penaltyAmount,
              },
            ),
          );
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('درخواست با موفقیت تایید شد'),
              backgroundColor: Colors.green,
            ),
          );
          _loadRequests();
          widget.onDataChanged?.call();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(approveResult['error'] as String? ?? 'خطا'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _processingIds.remove(request.id));
    }
  }

  Future<void> _rejectRequest(PayoutRequest request) async {
    if (_processingIds.contains(request.id)) return;
    final reasonController = TextEditingController();
    bool? result;
    String reasonText = '';

    try {
      result = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('رد درخواست برداشت'),
          content: TextField(
            controller: reasonController,
            decoration: const InputDecoration(
              labelText: 'دلیل رد',
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('انصراف'),
            ),
            ElevatedButton(
              onPressed: () {
                if (reasonController.text.trim().isNotEmpty) {
                  Navigator.pop(context, true);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('رد'),
            ),
          ],
        ),
      );
      reasonText = reasonController.text.trim();
    } finally {
      reasonController.dispose();
    }

    if (!(result ?? false) || reasonText.isEmpty || !mounted) return;
    setState(() => _processingIds.add(request.id));
    try {
      final rejectResult = await _payoutService.rejectPayoutRequest(
        requestId: request.id,
        reason: reasonText,
      );

      if (mounted) {
        if (rejectResult['success'] == true) {
          unawaited(
            AdminConsoleService.instance.recordAudit(
              module: 'finance',
              action: 'payout_rejected',
              severity: 'warning',
              summary: 'رد درخواست برداشت ${request.formattedAmount}',
              targetType: 'payout_request',
              targetId: request.id,
              reason: reasonText,
            ),
          );
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('درخواست رد شد'),
              backgroundColor: Colors.orange,
            ),
          );
          _loadRequests();
          widget.onDataChanged?.call();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(rejectResult['error'] as String? ?? 'خطا'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _processingIds.remove(request.id));
    }
  }

  Future<void> _completePayout(PayoutRequest request) async {
    if (_processingIds.contains(request.id)) return;
    var reference = '';
    final form = GlobalKey<FormState>();
    final confirmedReference = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ثبت تسویه بانکی'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'پس از واریز ${request.formattedFinalAmount} به حساب مربی، شماره پیگیری بانکی را ثبت کنید.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'شماره پیگیری بانکی',
                ),
                maxLength: 100,
                onChanged: (value) => reference = value.trim(),
                validator: (value) => (value?.trim().length ?? 0) >= 4
                    ? null
                    : 'شماره پیگیری معتبر وارد کنید',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, reference);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('تایید'),
          ),
        ],
      ),
    );

    if (confirmedReference == null || !mounted) return;
    setState(() => _processingIds.add(request.id));
    try {
      final completeResult = await _payoutService.completePayout(
        requestId: request.id,
        reference: confirmedReference,
      );

      if (mounted) {
        if (completeResult['success'] == true) {
          unawaited(
            AdminConsoleService.instance.recordAudit(
              module: 'finance',
              action: 'payout_completed',
              severity: 'warning',
              summary: 'ثبت تسویه بانکی ${request.formattedFinalAmount}',
              targetType: 'payout_request',
              targetId: request.id,
              afterState: {'reference': confirmedReference},
            ),
          );
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تسویه بانکی ثبت شد'),
              backgroundColor: Colors.green,
            ),
          );
          _loadRequests();
          widget.onDataChanged?.call();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(completeResult['error'] as String? ?? 'خطا'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _processingIds.remove(request.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // فیلترها و جستجو
        Container(
          padding: EdgeInsets.all(16.w),
          color: isDark ? AppTheme.darkCardColor : AppTheme.lightCardColor,
          child: Column(
            children: [
              // جستجو
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'جستجو بر اساس نام مربی، شماره کارت...',
                  prefixIcon: const Icon(LucideIcons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(LucideIcons.x),
                          onPressed: _searchController.clear,
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  filled: true,
                  fillColor: isDark
                      ? AppTheme.darkBackgroundColor
                      : AppTheme.lightBackgroundColor,
                ),
              ),
              SizedBox(height: 12.h),
              // فیلترها
              Row(
                children: [
                  Expanded(
                    child: DropdownButton<PayoutRequestStatus?>(
                      value: _filterStatus,
                      isExpanded: true,
                      hint: const Text('وضعیت'),
                      items: [
                        const DropdownMenuItem(child: Text('همه وضعیت‌ها')),
                        ...PayoutRequestStatus.values.map(
                          (status) => DropdownMenuItem(
                            value: status,
                            child: Text(_getStatusText(status)),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => _filterStatus = value);
                        _filterRequests();
                      },
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final DateTimeRange? picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                          initialDateRange:
                              _startDate != null && _endDate != null
                              ? DateTimeRange(
                                  start: _startDate!,
                                  end: _endDate!,
                                )
                              : null,
                        );
                        if (picked != null) {
                          setState(() {
                            _startDate = DateTime(
                              picked.start.year,
                              picked.start.month,
                              picked.start.day,
                            );
                            _endDate = DateTime(
                              picked.end.year,
                              picked.end.month,
                              picked.end.day,
                              23,
                              59,
                              59,
                              999,
                            );
                          });
                          _filterRequests();
                        }
                      },
                      icon: const Icon(LucideIcons.calendar),
                      label: Text(
                        _startDate != null && _endDate != null
                            ? '${_startDate!.day}/${_startDate!.month} - ${_endDate!.day}/${_endDate!.month}'
                            : 'بازه زمانی',
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  if (_startDate != null || _endDate != null)
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _startDate = null;
                          _endDate = null;
                        });
                        _filterRequests();
                      },
                      icon: const Icon(LucideIcons.x),
                      tooltip: 'حذف فیلتر تاریخ',
                    ),
                  SizedBox(width: 8.w),
                  IconButton(
                    onPressed: _loadRequests,
                    icon: const Icon(LucideIcons.refreshCw),
                    tooltip: 'بروزرسانی',
                  ),
                ],
              ),
            ],
          ),
        ),

        // لیست درخواست‌ها
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppTheme.goldColor),
                )
              : _filteredRequests.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        LucideIcons.searchX,
                        size: 64.sp,
                        color: isDark
                            ? AppTheme.darkTextColor.withValues(alpha: 0.3)
                            : AppTheme.lightTextSecondary,
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        'درخواستی یافت نشد',
                        style: TextStyle(
                          color: isDark
                              ? AppTheme.darkTextColor.withValues(alpha: 0.5)
                              : AppTheme.lightTextSecondary,
                          fontSize: 16.sp,
                        ),
                      ),
                      if (_filterStatus != null ||
                          _startDate != null ||
                          _endDate != null ||
                          _searchController.text.isNotEmpty) ...[
                        SizedBox(height: 8.h),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _filterStatus = null;
                              _startDate = null;
                              _endDate = null;
                              _searchController.clear();
                            });
                            _filterRequests();
                          },
                          child: const Text('حذف فیلترها'),
                        ),
                      ],
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadRequests,
                  color: AppTheme.goldColor,
                  child: ListView.builder(
                    padding: EdgeInsets.all(16.w),
                    itemCount: _filteredRequests.length,
                    itemBuilder: (context, index) {
                      final request = _filteredRequests[index];
                      return _buildRequestCard(context, request, isDark);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildRequestCard(
    BuildContext context,
    PayoutRequest request,
    bool isDark,
  ) {
    final trainer = _trainerProfiles[request.trainerId];
    final trainerName = trainer != null
        ? '${trainer['first_name'] ?? ''} ${trainer['last_name'] ?? ''}'.trim()
        : 'مربی ناشناس';
    final trainerUsername = trainer?['username'] as String?;

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkCardColor : AppTheme.lightCardColor,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: Color(
            int.parse(request.statusColor.replaceFirst('#', '0xFF')),
          ),
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مربی: $trainerName${trainerUsername != null ? ' (@$trainerUsername)' : ''}',
                      style: TextStyle(
                        color: isDark
                            ? AppTheme.darkTextColor.withValues(alpha: 0.7)
                            : AppTheme.lightTextSecondary,
                        fontSize: 12.sp,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'مبلغ: ${request.formattedAmount}',
                      style: TextStyle(
                        color: isDark
                            ? AppTheme.darkTextColor
                            : AppTheme.lightTextColor,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (request.hasPenalty) ...[
                      SizedBox(height: 4.h),
                      Text(
                        'جریمه: ${request.formattedPenaltyAmount}',
                        style: TextStyle(color: Colors.red, fontSize: 14.sp),
                      ),
                      if (request.penaltyReason != null) ...[
                        SizedBox(height: 2.h),
                        Text(
                          'دلیل: ${request.penaltyReason}',
                          style: TextStyle(
                            color: Colors.red.withValues(alpha: 0.7),
                            fontSize: 12.sp,
                          ),
                        ),
                      ],
                    ],
                    if (request.finalAmount != null) ...[
                      SizedBox(height: 4.h),
                      Text(
                        'مبلغ نهایی: ${request.formattedFinalAmount}',
                        style: TextStyle(
                          color: AppTheme.goldColor,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: Color(
                    int.parse(request.statusColor.replaceFirst('#', '0xFF')),
                  ).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  request.statusText,
                  style: TextStyle(
                    color: Color(
                      int.parse(request.statusColor.replaceFirst('#', '0xFF')),
                    ),
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Divider(
            color: isDark
                ? AppTheme.darkGreySeparator.withValues(alpha: 0.3)
                : AppTheme.lightDividerColor.withValues(alpha: 0.5),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                child: Text(
                  'شماره کارت: ${request.maskedCardNumber}',
                  style: TextStyle(
                    color: isDark
                        ? AppTheme.darkTextColor.withValues(alpha: 0.7)
                        : AppTheme.lightTextSecondary,
                    fontSize: 14.sp,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'کپی شماره کارت کامل',
                icon: Icon(
                  LucideIcons.copy,
                  size: 16.sp,
                  color: AppTheme.goldColor,
                ),
                onPressed: () {
                  unawaited(
                    Clipboard.setData(ClipboardData(text: request.cardNumber)),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('شماره کارت کامل کپی شد'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            'صاحب کارت: ${request.cardOwnerName}',
            style: TextStyle(
              color: isDark
                  ? AppTheme.darkTextColor.withValues(alpha: 0.7)
                  : AppTheme.lightTextSecondary,
              fontSize: 14.sp,
            ),
          ),
          if (request.bankName != null) ...[
            SizedBox(height: 4.h),
            Text(
              'بانک: ${request.bankName}',
              style: TextStyle(
                color: isDark
                    ? AppTheme.darkTextColor.withValues(alpha: 0.7)
                    : AppTheme.lightTextSecondary,
                fontSize: 14.sp,
              ),
            ),
          ],
          SizedBox(height: 4.h),
          Text(
            'تاریخ درخواست: ${_formatDate(request.createdAt)}',
            style: TextStyle(
              color: isDark
                  ? AppTheme.darkTextColor.withValues(alpha: 0.5)
                  : AppTheme.lightTextSecondary.withValues(alpha: 0.7),
              fontSize: 12.sp,
            ),
          ),
          if (request.adminNotes != null) ...[
            SizedBox(height: 8.h),
            Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(
                color: isDark
                    ? AppTheme.darkBackgroundColor
                    : AppTheme.lightBackgroundColor,
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Text(
                'یادداشت: ${request.adminNotes}',
                style: TextStyle(
                  color: isDark
                      ? AppTheme.darkTextColor.withValues(alpha: 0.7)
                      : AppTheme.lightTextSecondary,
                  fontSize: 12.sp,
                ),
              ),
            ),
          ],
          SizedBox(height: 12.h),

          // دکمه‌های عملیات
          if (request.status == PayoutRequestStatus.pending) ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _processingIds.contains(request.id)
                        ? null
                        : () => _rejectRequest(request),
                    icon: const Icon(LucideIcons.x, size: 16),
                    label: const Text('رد'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _processingIds.contains(request.id)
                        ? null
                        : () => _approveRequest(request),
                    icon: const Icon(LucideIcons.check, size: 16),
                    label: const Text('تایید'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.goldColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (request.status == PayoutRequestStatus.approved) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _processingIds.contains(request.id)
                    ? null
                    : () => _completePayout(request),
                icon: const Icon(LucideIcons.checkCircle, size: 16),
                label: const Text('تکمیل پرداخت'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _getStatusText(PayoutRequestStatus status) {
    switch (status) {
      case PayoutRequestStatus.pending:
        return 'در انتظار';
      case PayoutRequestStatus.approved:
        return 'تایید شده';
      case PayoutRequestStatus.rejected:
        return 'رد شده';
      case PayoutRequestStatus.completed:
        return 'پرداخت شده';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
