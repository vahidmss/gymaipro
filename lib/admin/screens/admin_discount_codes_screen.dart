import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/admin/services/admin_console_service.dart';
import 'package:gymaipro/admin/services/admin_service.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/utils/version_utils.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// صفحه مدیریت کدهای تخفیف
class AdminDiscountCodesScreen extends StatefulWidget {
  const AdminDiscountCodesScreen({super.key});

  /// فرمت مجاز کد تخفیف همسو با سرور (`finance.resources.ts`)
  static final RegExp codePattern = RegExp(r'^[A-Z0-9_-]{3,64}$');

  static String? validateDiscountInput({
    required String code,
    required String type,
    required int? rawValue,
    int? maxUsage,
    DateTime? expiryDate,
    DateTime? now,
  }) {
    final normalizedCode = code.trim().toUpperCase();
    if (!codePattern.hasMatch(normalizedCode)) {
      return 'کد تخفیف باید ۳ تا ۶۴ کاراکتر انگلیسی، عدد، - یا _ باشد';
    }
    if (rawValue == null || rawValue <= 0) {
      return type == 'percentage'
          ? 'درصد تخفیف باید بین ۱ تا ۱۰۰ باشد'
          : 'مبلغ تخفیف باید بیشتر از صفر باشد';
    }
    if (type == 'percentage' && rawValue > 100) {
      return 'درصد تخفیف باید بین ۱ تا ۱۰۰ باشد';
    }
    if (maxUsage != null && maxUsage <= 0) {
      return 'حداکثر تعداد استفاده باید عدد مثبت باشد';
    }
    if (expiryDate != null && !expiryDate.isAfter(now ?? DateTime.now())) {
      return 'تاریخ انقضا باید در آینده باشد';
    }
    return null;
  }

  @override
  State<AdminDiscountCodesScreen> createState() => _AdminDiscountCodesScreenState();
}

class _AdminDiscountCodesScreenState extends State<AdminDiscountCodesScreen> {
  final AdminService _adminService = AdminService();
  final Set<String> _busyIds = <String>{};
  List<Map<String, dynamic>> _codes = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadCodes();
  }

  Future<void> _loadCodes() async {
    setState(() => _isLoading = true);
    try {
      final codes = await _adminService.getAllDiscountCodes();
      if (mounted) {
        setState(() {
          _codes = codes;
          _isLoading = false;
        });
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

  Future<void> _createDiscountCode() async {
    final codeController = TextEditingController();
    final valueController = TextEditingController();
    final maxUsageController = TextEditingController();
    String selectedType = 'percentage';
    bool isActive = true;
    DateTime? expiryDate;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('ایجاد کد تخفیف جدید'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeController,
                  decoration: const InputDecoration(
                    labelText: 'کد تخفیف (حروف انگلیسی و عدد)',
                    hintText: 'مثال: NOWRUZ20',
                    border: OutlineInputBorder(),
                  ),
                ),
                SizedBox(height: 16.h),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(
                    labelText: 'نوع تخفیف',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'percentage', child: Text('درصدی')),
                    DropdownMenuItem(value: 'fixed', child: Text('مبلغ ثابت (تومان)')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedType = value);
                    }
                  },
                ),
                SizedBox(height: 16.h),
                TextField(
                  controller: valueController,
                  decoration: InputDecoration(
                    labelText: selectedType == 'percentage'
                        ? 'درصد تخفیف (۱ تا ۱۰۰)'
                        : 'مبلغ تخفیف (تومان)',
                    border: const OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                ),
                SizedBox(height: 16.h),
                TextField(
                  controller: maxUsageController,
                  decoration: const InputDecoration(
                    labelText: 'حداکثر استفاده (اختیاری)',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final now = DateTime.now();
                          final tomorrow = DateTime(now.year, now.month, now.day + 1);
                          final picked = await showDatePicker(
                            context: context,
                            firstDate: tomorrow,
                            lastDate: DateTime(now.year + 5),
                            initialDate: expiryDate != null && expiryDate!.isAfter(now)
                                ? expiryDate!
                                : tomorrow.add(const Duration(days: 29)),
                          );
                          if (picked != null) {
                            setDialogState(() {
                              expiryDate = DateTime(
                                picked.year,
                                picked.month,
                                picked.day,
                                23,
                                59,
                                59,
                              );
                            });
                          }
                        },
                        icon: const Icon(LucideIcons.calendar, size: 16),
                        label: Text(
                          expiryDate == null
                              ? 'تاریخ انقضا (اختیاری)'
                              : 'انقضا: ${TrainerConsoleFormat.jalaliDate(expiryDate)}',
                        ),
                      ),
                    ),
                    if (expiryDate != null)
                      IconButton(
                        tooltip: 'حذف تاریخ انقضا',
                        onPressed: () => setDialogState(() => expiryDate = null),
                        icon: const Icon(LucideIcons.x, size: 16),
                      ),
                  ],
                ),
                SizedBox(height: 8.h),
                SwitchListTile(
                  title: const Text('فعال'),
                  value: isActive,
                  onChanged: (value) {
                    setDialogState(() => isActive = value);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('لغو'),
            ),
            TextButton(
              onPressed: () {
                if (codeController.text.trim().isNotEmpty &&
                    valueController.text.trim().isNotEmpty) {
                  Navigator.pop(context, true);
                }
              },
              child: const Text('ایجاد'),
            ),
          ],
        ),
      ),
    );

    final normalizedVal = VersionUtils.normalizeDigits(valueController.text).trim();
    final rawValue = int.tryParse(normalizedVal);
    final normalizedCode = codeController.text.trim().toUpperCase();
    final normalizedMax = VersionUtils.normalizeDigits(maxUsageController.text).trim();
    final maxUsage = normalizedMax.isNotEmpty ? int.tryParse(normalizedMax) : null;
    final hasInvalidMax = normalizedMax.isNotEmpty && maxUsage == null;

    codeController.dispose();
    valueController.dispose();
    maxUsageController.dispose();

    if (confirmed != true || !mounted) return;

    final validationError = hasInvalidMax
        ? 'حداکثر تعداد استفاده باید عدد صحیح باشد'
        : AdminDiscountCodesScreen.validateDiscountInput(
            code: normalizedCode,
            type: selectedType,
            rawValue: rawValue,
            maxUsage: maxUsage,
            expiryDate: expiryDate,
          );
    if (validationError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(validationError),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final codeData = <String, dynamic>{
      'code': normalizedCode,
      'title': 'کد تخفیف $normalizedCode',
      'type': selectedType,
      // Backend expects fixed discount value in Rials (Tomans * 10).
      'value': selectedType == 'fixed' ? rawValue! * 10 : rawValue!,
      'max_total_usage': maxUsage,
      if (expiryDate != null) 'expiry_date': expiryDate!.toIso8601String(),
      'status': isActive ? 'active' : 'inactive',
      'is_active': isActive,
    };

    try {
      final success = await _adminService.createDiscountCode(codeData);
      if (success) {
        await AdminConsoleService.instance.recordAudit(
          module: 'pricing',
          action: 'DISCOUNT_CREATED',
          targetType: 'discount',
          targetId: normalizedCode,
          summary: 'ایجاد کد تخفیف $normalizedCode',
          afterState: codeData,
        );
      }
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('کد تخفیف با موفقیت ایجاد شد'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadCodes();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در ایجاد کد تخفیف'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(GymErrorCopy.from(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _toggleCodeStatus(String codeId, bool currentStatus) async {
    if (_busyIds.contains(codeId)) return;
    final nextActive = !currentStatus;
    if (!nextActive) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('غیرفعال‌سازی کد تخفیف'),
          content: const Text(
            'آیا مطمئن هستید که می‌خواهید این کد تخفیف را غیرفعال کنید؟ کاربران دیگر نمی‌توانند از آن استفاده کنند.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لغو'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('غیرفعال کن'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _busyIds.add(codeId));
    try {
      final success = await _adminService.updateDiscountCode(
        codeId,
        {
          'status': nextActive ? 'active' : 'inactive',
          'is_active': nextActive,
        },
      );
      if (success) {
        await AdminConsoleService.instance.recordAudit(
          module: 'pricing',
          action: nextActive ? 'DISCOUNT_ENABLED' : 'DISCOUNT_DISABLED',
          targetType: 'discount',
          targetId: codeId,
          summary: nextActive ? 'فعال‌سازی کد تخفیف' : 'غیرفعال‌سازی کد تخفیف',
        );
      }
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(nextActive ? 'کد تخفیف فعال شد' : 'کد تخفیف غیرفعال شد'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadCodes();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در تغییر وضعیت'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(GymErrorCopy.from(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(codeId));
    }
  }

  Future<void> _deleteCode(String codeId) async {
    if (_busyIds.contains(codeId)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('بایگانی و غیرفعال‌سازی کد تخفیف'),
        content: const Text(
          'سوابق مالی حذف نمی‌شوند؛ این کد به حالت غیرفعال (بایگانی) تغییر وضعیت می‌دهد. ادامه می‌دهید؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لغو'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('غیرفعال و بایگانی'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(codeId));
    try {
      final success = await _adminService.deleteDiscountCode(codeId);
      if (success) {
        await AdminConsoleService.instance.recordAudit(
          module: 'pricing',
          action: 'DISCOUNT_ARCHIVED',
          severity: 'warning',
          targetType: 'discount',
          targetId: codeId,
          summary: 'غیرفعال‌سازی و بایگانی کد تخفیف',
        );
      }
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('کد تخفیف با موفقیت غیرفعال و بایگانی شد'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadCodes();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در بایگانی کد تخفیف'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(GymErrorCopy.from(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(codeId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        Container(
          padding: EdgeInsets.all(16.w),
          color: isDark ? AppTheme.darkCardColor : AppTheme.lightCardColor,
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _createDiscountCode,
                  icon: const Icon(LucideIcons.plus),
                  label: const Text('ایجاد کد تخفیف جدید'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.goldColor,
                    foregroundColor: AppTheme.onGoldColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.goldColor,
                  ),
                )
              : _codes.isEmpty
                  ? Center(
                      child: Text(
                        'کد تخفیفی یافت نشد',
                        style: TextStyle(
                          color: isDark
                              ? AppTheme.darkTextColor.withValues(alpha: 0.7)
                              : AppTheme.lightTextSecondary,
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadCodes,
                      color: AppTheme.goldColor,
                      child: ListView.builder(
                        itemCount: _codes.length,
                        itemBuilder: (context, index) {
                          final code = _codes[index];
                          final codeText = code['code'] as String? ?? '';
                          final type = code['type'] as String? ?? 'percentage';
                          final value = (code['value'] as num?)?.toInt() ?? 0;
                          final maxUsage =
                              (code['max_total_usage'] as num?)?.toInt() ??
                              (code['max_usage'] as num?)?.toInt();
                          final usedCount =
                              (code['used_count'] as num?)?.toInt() ?? 0;
                          final isActive = code['status'] != null
                              ? code['status'] == 'active'
                              : (code['is_active'] as bool? ?? true);

                          return Card(
                            margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                            color: isDark ? AppTheme.darkCardColor : AppTheme.lightCardColor,
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.goldColor.withValues(alpha: 0.2),
                                child: const Icon(LucideIcons.ticket),
                              ),
                              title: Text(
                                codeText,
                                style: TextStyle(
                                  color: isDark ? AppTheme.darkTextColor : AppTheme.lightTextColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18.sp,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    type == 'percentage'
                                        ? '${TrainerConsoleFormat.count(value)}٪ تخفیف'
                                        : '${TrainerConsoleFormat.tomanFromRial(value)} تخفیف',
                                    style: TextStyle(
                                      color: isDark
                                          ? AppTheme.darkTextColor.withValues(alpha: 0.7)
                                          : AppTheme.lightTextSecondary,
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    maxUsage != null
                                        ? 'استفاده شده: $usedCount / $maxUsage'
                                        : 'استفاده شده: $usedCount',
                                    style: TextStyle(
                                      color: isDark
                                          ? AppTheme.darkTextColor.withValues(alpha: 0.5)
                                          : AppTheme.lightTextSecondary,
                                      fontSize: 12.sp,
                                    ),
                                  ),
                                  if (!isActive)
                                    Chip(
                                      label: const Text('غیرفعال'),
                                      backgroundColor: Colors.grey.withValues(alpha: 0.2),
                                      padding: EdgeInsets.zero,
                                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                ],
                              ),
                              trailing: PopupMenuButton<void>(
                                icon: const Icon(LucideIcons.moreVertical),
                                itemBuilder: (context) => [
                                  PopupMenuItem<void>(
                                    child: Row(
                                      children: [
                                        Icon(
                                          isActive ? LucideIcons.pause : LucideIcons.play,
                                          size: 18,
                                        ),
                                        SizedBox(width: 8.w),
                                        Text(isActive ? 'غیرفعال کردن' : 'فعال کردن'),
                                      ],
                                    ),
                                    onTap: () => _toggleCodeStatus(
                                      code['id'] as String,
                                      isActive,
                                    ),
                                  ),
                                  PopupMenuItem<void>(
                                    child: Row(
                                      children: [
                                        const Icon(LucideIcons.trash2, size: 18, color: Colors.red),
                                        SizedBox(width: 8.w),
                                        const Text(
                                          'حذف',
                                          style: TextStyle(color: Colors.red),
                                        ),
                                      ],
                                    ),
                                    onTap: () => _deleteCode(code['id'] as String),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}

