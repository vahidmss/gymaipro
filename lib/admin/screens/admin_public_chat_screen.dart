import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/admin/services/admin_console_service.dart';
import 'package:gymaipro/admin/services/admin_service.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// صفحه مدیریت چت عمومی
class AdminPublicChatScreen extends StatefulWidget {
  const AdminPublicChatScreen({super.key});

  @override
  State<AdminPublicChatScreen> createState() => _AdminPublicChatScreenState();
}

class _AdminPublicChatScreenState extends State<AdminPublicChatScreen> {
  final AdminService _adminService = AdminService();
  final Set<String> _busyIds = <String>{};
  List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _blockedUsers = [];
  bool _isLoading = false;
  bool _isLoadingBlocked = false;
  bool _showDeleted = false;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _loadBlockedUsers();
  }

  Future<void> _loadMessages() async {
    setState(() => _isLoading = true);
    try {
      final messages = await _adminService.getAllPublicChatMessages(
        includeDeleted: _showDeleted,
      );
      if (mounted) {
        setState(() {
          _messages = messages;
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

  Future<void> _loadBlockedUsers() async {
    setState(() => _isLoadingBlocked = true);
    try {
      final blocked = await _adminService.getPublicChatBlockedUsers();
      if (mounted) {
        setState(() {
          _blockedUsers = blocked;
          _isLoadingBlocked = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingBlocked = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(GymErrorCopy.from(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteMessage(String messageId) async {
    final lockKey = 'del:$messageId';
    if (_busyIds.contains(lockKey)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف پیام'),
        content: const Text('آیا مطمئن هستید که می‌خواهید این پیام را حذف کنید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لغو'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(lockKey));
    try {
      final success = await _adminService.deletePublicChatMessage(messageId);
      if (success) {
        await AdminConsoleService.instance.recordAudit(
          module: 'moderation',
          action: 'PUBLIC_CHAT_MESSAGE_DELETED',
          severity: 'warning',
          targetType: 'public_message',
          targetId: messageId,
          summary: 'حذف پیام چت عمومی',
        );
      }
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('پیام با موفقیت حذف شد'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadMessages();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در حذف پیام'),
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
      if (mounted) setState(() => _busyIds.remove(lockKey));
    }
  }

  Future<void> _blockSenderOfMessage(Map<String, dynamic> message) async {
    final sender = message['sender'] as Map<String, dynamic>?;
    final senderId = sender?['id'] as String?;
    if (senderId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('شناسه فرستنده یافت نشد'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final lockKey = 'block:$senderId';
    if (_busyIds.contains(lockKey)) return;

    final reasonController = TextEditingController(
      text: 'به علت نقض قوانین، تا ۳ روز از چت عمومی مسدود شده‌اید. در صورت نیاز با پشتیبانی تماس بگیرید.',
    );
    Duration selectedDuration = const Duration(days: 3);
    bool? confirmed;
    String reason = '';

    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => StatefulBuilder(
          builder: (dialogCtx, setDialogState) => AlertDialog(
            title: const Text('مسدود کردن در چت عمومی'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('مدت مسدودیت را انتخاب کنید:'),
                const SizedBox(height: 8),
                DropdownButton<Duration>(
                  value: selectedDuration,
                  items: const [
                    DropdownMenuItem(
                      value: Duration(days: 1),
                      child: Text('۱ روز'),
                    ),
                    DropdownMenuItem(
                      value: Duration(days: 3),
                      child: Text('۳ روز'),
                    ),
                    DropdownMenuItem(
                      value: Duration(days: 7),
                      child: Text('۷ روز'),
                    ),
                    DropdownMenuItem(
                      value: Duration(days: 30),
                      child: Text('۳۰ روز'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedDuration = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'متن پیام / دلیل مسدودسازی (الزامی)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx, false),
                child: const Text('لغو'),
              ),
              TextButton(
                onPressed: () {
                  if (reasonController.text.trim().isNotEmpty) {
                    Navigator.pop(dialogCtx, true);
                  }
                },
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('مسدود کن'),
              ),
            ],
          ),
        ),
      );
      reason = reasonController.text.trim();
    } finally {
      reasonController.dispose();
    }

    if (confirmed != true || !mounted) return;
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ثبت دلیل مسدودسازی الزامی است'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _busyIds.add(lockKey));
    try {
      final success = await _adminService.blockUserInPublicChat(
        userId: senderId,
        duration: selectedDuration,
        reason: reason,
      );
      if (success) {
        await AdminConsoleService.instance.recordAudit(
          module: 'moderation',
          action: 'PUBLIC_CHAT_USER_BLOCKED',
          severity: 'warning',
          targetType: 'user',
          targetId: senderId,
          summary: 'مسدودسازی کاربر در چت عمومی (${selectedDuration.inDays} روز)',
          reason: reason,
        );
      }
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('کاربر در چت عمومی مسدود شد'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadBlockedUsers();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در مسدود کردن کاربر'),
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
      if (mounted) setState(() => _busyIds.remove(lockKey));
    }
  }

  Future<void> _restoreMessage(String messageId) async {
    final lockKey = 'restore:$messageId';
    if (_busyIds.contains(lockKey)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بازیابی پیام'),
        content: const Text('آیا می‌خواهید این پیام دوباره در چت عمومی نمایش داده شود؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('لغو'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('بازیابی'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(lockKey));
    try {
      final success = await _adminService.restorePublicChatMessage(messageId);
      if (success) {
        await AdminConsoleService.instance.recordAudit(
          module: 'moderation',
          action: 'PUBLIC_CHAT_MESSAGE_RESTORED',
          targetType: 'public_message',
          targetId: messageId,
          summary: 'بازیابی پیام حذف‌شده در چت عمومی',
        );
      }
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('پیام با موفقیت بازیابی شد'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadMessages();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در بازیابی پیام'),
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
      if (mounted) setState(() => _busyIds.remove(lockKey));
    }
  }

  Future<void> _unblockUser(String userId) async {
    final lockKey = 'unblock:$userId';
    if (userId.isEmpty || _busyIds.contains(lockKey)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('رفع بلاک چت عمومی'),
        content: const Text('آیا می‌خواهید دسترسی ارسال پیام این کاربر در چت عمومی بازیابی شود؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('لغو'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('رفع بلاک'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(lockKey));
    try {
      final success = await _adminService.unblockUserInPublicChat(userId);
      if (success) {
        await AdminConsoleService.instance.recordAudit(
          module: 'moderation',
          action: 'PUBLIC_CHAT_USER_UNBLOCKED',
          targetType: 'user',
          targetId: userId,
          summary: 'رفع مسدودیت کاربر در چت عمومی',
        );
      }
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('کاربر از بلاک چت عمومی خارج شد'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadBlockedUsers();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در رفع بلاک کاربر'),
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
      if (mounted) setState(() => _busyIds.remove(lockKey));
    }
  }

  String _getSenderName(Map<String, dynamic> message) {
    final sender = message['sender'] as Map<String, dynamic>?;
    if (sender == null) return 'کاربر ناشناس';

    final firstName = sender['first_name'] as String?;
    final lastName = sender['last_name'] as String?;
    final username = sender['username'] as String?;

    if (firstName != null && lastName != null) {
      return '$firstName $lastName';
    } else if (firstName != null) {
      return firstName;
    } else if (username != null) {
      return username;
    }
    return 'کاربر ناشناس';
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return '';
    try {
      final date = DateTime.parse(dateString);
      return '${date.year}/${date.month}/${date.day} ${date.hour}:${date.minute}';
    } catch (e) {
      return dateString;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            labelColor: AppTheme.goldColor,
            unselectedLabelColor: isDark
                ? AppTheme.darkTextColor.withValues(alpha: 0.6)
                : AppTheme.lightTextSecondary,
            indicatorColor: AppTheme.goldColor,
            tabs: const [
              Tab(
                icon: Icon(LucideIcons.messageCircle),
                text: 'پیام‌ها',
              ),
              Tab(
                icon: Icon(LucideIcons.userX),
                text: 'کاربران مسدود',
              ),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                // تب پیام‌ها
                Column(
                  children: [
                    // فیلتر
                    Container(
                      padding: EdgeInsets.all(16.w),
                      color: isDark
                          ? AppTheme.darkCardColor
                          : AppTheme.lightCardColor,
                      child: Row(
                        children: [
                          Expanded(
                            child: SwitchListTile(
                              title: const Text('نمایش پیام‌های حذف شده'),
                              value: _showDeleted,
                              onChanged: (value) {
                                setState(() => _showDeleted = value);
                                _loadMessages();
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    // لیست پیام‌ها
                    Expanded(
                      child: _isLoading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppTheme.goldColor,
                              ),
                            )
                          : _messages.isEmpty
                              ? Center(
                                  child: Text(
                                    'پیامی یافت نشد',
                                    style: TextStyle(
                                      color: isDark
                                          ? AppTheme.darkTextColor
                                              .withValues(alpha: 0.7)
                                          : AppTheme.lightTextSecondary,
                                    ),
                                  ),
                                )
                              : RefreshIndicator(
                                  onRefresh: _loadMessages,
                                  color: AppTheme.goldColor,
                                  child: ListView.builder(
                                    itemCount: _messages.length,
                                    itemBuilder: (context, index) {
                                      final message = _messages[index];
                                      final isDeleted =
                                          message['is_deleted'] as bool? ??
                                              false;

                                      return Card(
                                        margin: EdgeInsets.symmetric(
                                          horizontal: 16.w,
                                          vertical: 8.h,
                                        ),
                                        color: isDark
                                            ? AppTheme.darkCardColor
                                            : AppTheme.lightCardColor,
                                        child: ListTile(
                                          leading: CircleAvatar(
                                            backgroundColor: isDeleted
                                                ? Colors.grey
                                                    .withValues(alpha: 0.2)
                                                : AppTheme.goldColor
                                                    .withValues(alpha: 0.2),
                                            child: Icon(
                                              isDeleted
                                                  ? LucideIcons.trash2
                                                  : LucideIcons.messageCircle,
                                              color: isDeleted
                                                  ? Colors.grey
                                                  : AppTheme.goldColor,
                                            ),
                                          ),
                                          title: Text(
                                            _getSenderName(message),
                                            style: TextStyle(
                                              color: isDark
                                                  ? AppTheme.darkTextColor
                                                  : AppTheme.lightTextColor,
                                              fontWeight: FontWeight.bold,
                                              decoration: isDeleted
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                            ),
                                          ),
                                          subtitle: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                message['message']
                                                        as String? ??
                                                    '',
                                                style: TextStyle(
                                                  color: isDeleted
                                                      ? Colors.grey
                                                      : (isDark
                                                          ? AppTheme
                                                              .darkTextColor
                                                              .withValues(
                                                                alpha: 0.7,
                                                              )
                                                          : AppTheme
                                                              .lightTextSecondary),
                                                  decoration: isDeleted
                                                      ? TextDecoration
                                                          .lineThrough
                                                      : null,
                                                ),
                                              ),
                                              SizedBox(height: 4.h),
                                              Text(
                                                _formatDate(
                                                  message['created_at']
                                                      as String?,
                                                ),
                                                style: TextStyle(
                                                  color: isDark
                                                      ? AppTheme.darkTextColor
                                                          .withValues(
                                                              alpha: 0.5)
                                                      : AppTheme
                                                          .lightTextSecondary,
                                                  fontSize: 12.sp,
                                                ),
                                              ),
                                            ],
                                          ),
                                          trailing: PopupMenuButton(
                                            icon: const Icon(
                                              LucideIcons.moreVertical,
                                            ),
                                            itemBuilder: (context) => [
                                              PopupMenuItem<void>(
                                                child: Row(
                                                  children: [
                                                    const Icon(
                                                      LucideIcons.userX,
                                                      size: 18,
                                                      color: Colors.orange,
                                                    ),
                                                    SizedBox(width: 8.w),
                                                    const Text(
                                                      'بلاک در چت عمومی',
                                                    ),
                                                  ],
                                                ),
                                                onTap: () =>
                                                    _blockSenderOfMessage(
                                                  message,
                                                ),
                                              ),
                                              if (isDeleted)
                                                PopupMenuItem<void>(
                                                  child: const Row(
                                                    children: [
                                                      Icon(
                                                        LucideIcons.rotateCcw,
                                                        size: 18,
                                                      ),
                                                      SizedBox(width: 8),
                                                      Text('بازیابی'),
                                                    ],
                                                  ),
                                                  onTap: () => _restoreMessage(
                                                    message['id'] as String,
                                                  ),
                                                )
                                              else
                                                PopupMenuItem<void>(
                                                  child: Row(
                                                    children: [
                                                      const Icon(
                                                        LucideIcons.trash2,
                                                        size: 18,
                                                        color: Colors.red,
                                                      ),
                                                      SizedBox(width: 8.w),
                                                      const Text(
                                                        'حذف',
                                                        style: TextStyle(
                                                          color: Colors.red,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  onTap: () => _deleteMessage(
                                                    message['id'] as String,
                                                  ),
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
                ),
                // تب کاربران مسدود
                if (_isLoadingBlocked) const Center(
                        child: CircularProgressIndicator(
                          color: AppTheme.goldColor,
                        ),
                      ) else _blockedUsers.isEmpty
                        ? Center(
                            child: Text(
                              'کاربر مسدودی یافت نشد',
                              style: TextStyle(
                                color: isDark
                                    ? AppTheme.darkTextColor
                                        .withValues(alpha: 0.7)
                                    : AppTheme.lightTextSecondary,
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _loadBlockedUsers,
                            color: AppTheme.goldColor,
                            child: ListView.builder(
                              itemCount: _blockedUsers.length,
                              itemBuilder: (context, index) {
                                final user = _blockedUsers[index];
                                final blockedUntilStr =
                                    user['public_chat_blocked_until']
                                        as String?;
                                final blockedUntil = blockedUntilStr != null
                                    ? DateTime.tryParse(blockedUntilStr)
                                    : null;
                                final reason =
                                    user['public_chat_block_reason']
                                            as String? ??
                                        '';

                                String name;
                                final firstName =
                                    user['first_name'] as String?;
                                final lastName =
                                    user['last_name'] as String?;
                                final username =
                                    user['username'] as String?;
                                if (firstName != null && lastName != null) {
                                  name = '$firstName $lastName';
                                } else if (firstName != null) {
                                  name = firstName;
                                } else if (username != null) {
                                  name = username;
                                } else {
                                  name = user['phone_number'] as String? ??
                                      'کاربر ناشناس';
                                }

                                String untilText = '';
                                if (blockedUntil != null) {
                                  untilText =
                                      'تا ${blockedUntil.toLocal().year}/${blockedUntil.toLocal().month.toString().padLeft(2, '0')}/${blockedUntil.toLocal().day.toString().padLeft(2, '0')}';
                                }

                                return Card(
                                  margin: EdgeInsets.symmetric(
                                    horizontal: 16.w,
                                    vertical: 8.h,
                                  ),
                                  color: isDark
                                      ? AppTheme.darkCardColor
                                      : AppTheme.lightCardColor,
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: Colors.red
                                          .withValues(alpha: 0.15),
                                      child: const Icon(
                                        LucideIcons.userX,
                                        color: Colors.red,
                                      ),
                                    ),
                                    title: Text(
                                      name,
                                      style: TextStyle(
                                        color: isDark
                                            ? AppTheme.darkTextColor
                                            : AppTheme.lightTextColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (reason.isNotEmpty) ...[
                                          Text(
                                            reason,
                                            style: TextStyle(
                                              color: isDark
                                                  ? AppTheme.darkTextColor
                                                      .withValues(alpha: 0.8)
                                                  : AppTheme
                                                      .lightTextSecondary,
                                            ),
                                          ),
                                          SizedBox(height: 4.h),
                                        ],
                                        if (untilText.isNotEmpty)
                                          Text(
                                            untilText,
                                            style: TextStyle(
                                              color: isDark
                                                  ? AppTheme.darkTextColor
                                                      .withValues(alpha: 0.6)
                                                  : AppTheme
                                                      .lightTextSecondary,
                                              fontSize: 12.sp,
                                            ),
                                          ),
                                      ],
                                    ),
                                    trailing: TextButton.icon(
                                      onPressed: _busyIds.contains('unblock:${user['id']}')
                                          ? null
                                          : () => _unblockUser(user['id'] as String? ?? ''),
                                      icon: const Icon(
                                        LucideIcons.undo2,
                                        size: 18,
                                      ),
                                      label: const Text('رفع بلاک'),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

