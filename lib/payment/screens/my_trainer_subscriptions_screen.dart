import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/payment/models/trainer_subscription.dart';
import 'package:gymaipro/payment/services/trainer_subscription_service.dart';
import 'package:gymaipro/payment/widgets/trainer_subscription_card.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:gymaipro/core/backend_client.dart';

/// صفحه اشتراک‌های مربی کاربر
class MyTrainerSubscriptionsScreen extends StatefulWidget {
  const MyTrainerSubscriptionsScreen({super.key});

  @override
  State<MyTrainerSubscriptionsScreen> createState() =>
      _MyTrainerSubscriptionsScreenState();
}

class _MyTrainerSubscriptionsScreenState
    extends State<MyTrainerSubscriptionsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TrainerSubscriptionService _subscriptionService =
      TrainerSubscriptionService();

  List<TrainerSubscription> _subscriptions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadSubscriptions();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadSubscriptions() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final currentUser = GymBackend.instance.client.auth.currentUser;
      if (currentUser != null) {
        final subscriptions = await _subscriptionService.getUserSubscriptions(
          currentUser.id,
        );
        if (!mounted) return;
        setState(() {
          _subscriptions = subscriptions;
          _isLoading = false;
        });
      } else if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'خطا در بارگذاری اشتراک‌ها. لطفاً دوباره تلاش کنید.',
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.backgroundColor,
        foregroundColor: context.textColor,
        title: Text(
          'اشتراک‌های مربی من',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            color: context.textColor,
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(LucideIcons.arrowRight, color: context.textColor),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.goldColor,
          labelColor: AppTheme.goldColor,
          unselectedLabelColor: context.textSecondary,
          tabs: const [
            Tab(
              child: Text(
                'همه',
                style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
              ),
            ),
            Tab(
              child: Text(
                'فعال',
                style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
              ),
            ),
            Tab(
              child: Text(
                'منقضی',
                style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
              ),
            ),
            Tab(
              child: Text(
                'در انتظار',
                style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildSubscriptionsList('all'),
          _buildSubscriptionsList('active'),
          _buildSubscriptionsList('expired'),
          _buildSubscriptionsList('pending'),
        ],
      ),
    );
  }

  Widget _buildSubscriptionsList(String filter) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.goldColor),
      );
    }

    final filteredSubscriptions = filter == 'all'
        ? _subscriptions
        : _subscriptions.where((s) {
            switch (filter) {
              case 'active':
                return s.isActive;
              case 'expired':
                return s.isExpired;
              case 'pending':
                return s.isPending;
              default:
                return true;
            }
          }).toList();

    if (filteredSubscriptions.isEmpty) {
      return _buildEmptyState(filter);
    }

    return RefreshIndicator(
      onRefresh: _loadSubscriptions,
      color: AppTheme.goldColor,
      child: ListView.builder(
        padding: EdgeInsets.all(16.w),
        itemCount: filteredSubscriptions.length,
        itemBuilder: (context, index) {
          final subscription = filteredSubscriptions[index];
          return TrainerSubscriptionCard(
            subscription: subscription,
            onTap: () => _showSubscriptionDetails(subscription),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(String filter) {
    String title;
    String message;
    IconData icon;

    switch (filter) {
      case 'active':
        title = 'اشتراک فعالی ندارید';
        message = 'هنوز هیچ اشتراک فعالی خریداری نکرده‌اید';
        icon = LucideIcons.userCheck;
      case 'expired':
        title = 'اشتراک منقضی‌ای ندارید';
        message = 'همه اشتراک‌های شما فعال هستند';
        icon = LucideIcons.clock;
      case 'pending':
        title = 'اشتراک در انتظاری ندارید';
        message = 'همه اشتراک‌های شما پرداخت شده‌اند';
        icon = LucideIcons.creditCard;
      default:
        title = 'اشتراکی ندارید';
        message = 'هنوز هیچ اشتراکی خریداری نکرده‌اید';
        icon = LucideIcons.userX;
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64.sp, color: context.textSecondary),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              color: context.textColor,
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              color: context.textSecondary,
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(LucideIcons.search),
            label: const Text(
              'جستجوی مربی',
              style: TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.goldColor,
              foregroundColor: AppTheme.onGoldColor,
              minimumSize: Size(48.w, 48.h),
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.r),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSubscriptionDetails(TrainerSubscription subscription) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        title: Text(
          'جزئیات اشتراک',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            color: context.textColor,
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('نوع خدمات', subscription.serviceTypeText),
              _buildDetailRow('وضعیت', subscription.statusText),
              _buildDetailRow('مبلغ', subscription.formattedFinalAmount),
              if (subscription.discountAmount > 0)
                _buildDetailRow('تخفیف', subscription.formattedDiscountAmount),
              _buildDetailRow(
                'تاریخ خرید',
                _formatDate(subscription.purchaseDate),
              ),
              if (subscription.programRegistrationDate != null)
                _buildDetailRow(
                  'ثبت برنامه',
                  _formatDate(subscription.programRegistrationDate!),
                ),
              if (subscription.firstUsageDate != null)
                _buildDetailRow(
                  'اولین استفاده',
                  _formatDate(subscription.firstUsageDate!),
                ),
              _buildDetailRow('انقضا', _formatDate(subscription.expiryDate)),
              if (subscription.hasDelay)
                _buildDetailRow(
                  'تاخیر مربی',
                  '${subscription.trainerDelayDays} روز',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'بستن',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                color: AppTheme.goldColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              color: context.textSecondary,
              fontSize: 14,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              color: context.textColor,
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
