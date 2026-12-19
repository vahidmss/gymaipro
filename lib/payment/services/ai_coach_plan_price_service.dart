import 'package:flutter/foundation.dart';
import 'package:gymaipro/payment/models/ai_coach_plan_price.dart';
import 'package:gymaipro/payment/models/coach_plan_catalog.dart';
import 'package:gymaipro/core/backend_client.dart';

/// سرویس قیمت پلن‌های مربی هوشمند
class AiCoachPlanPriceService {
  factory AiCoachPlanPriceService() => _instance;
  AiCoachPlanPriceService._internal();
  static final AiCoachPlanPriceService _instance =
      AiCoachPlanPriceService._internal();

  final BackendClient _client = GymBackend.instance.client;

  /// قیمت فعال یک پلن (با fallback کاتالوگ)
  Future<AiCoachPlanPrice> getActivePrice(String planId) async {
    try {
      final response = await _client
          .from('ai_coach_plan_prices')
          .select()
          .eq('plan_id', planId)
          .eq('is_active', true)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (response != null) {
        return AiCoachPlanPrice.fromJson(response);
      }
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت قیمت پلن $planId: $e');
      }
    }
    return AiCoachPlanPrice.fromJson({
      ...CoachPlanCatalog.fallbackPrice(planId).toJson(),
      'is_active': false,
    });
  }

  /// همه قیمت‌های فعال فروش‌پذیر
  Future<List<AiCoachPlanPrice>> getActiveSellablePrices() async {
    final results = <AiCoachPlanPrice>[];
    for (final planId in CoachPlanCatalog.sellablePlanIds) {
      final price = await getActivePrice(planId);
      if (price.isActive) results.add(price);
    }
    return results;
  }

  /// قیمت فعال برای پنل ادمین (خطا را منتشر می‌کند تا با پیش‌فرض اشتباه نشود)
  Future<AiCoachPlanPrice> getActivePriceForAdmin(String planId) async {
    final response = await _client
        .from('ai_coach_plan_prices')
        .select()
        .eq('plan_id', planId)
        .eq('is_active', true)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (response != null) {
      return AiCoachPlanPrice.fromJson(response);
    }
    return AiCoachPlanPrice.fromJson({
      ...CoachPlanCatalog.fallbackPrice(planId).toJson(),
      'is_active': false,
    });
  }

  /// همه ردیف‌ها برای ادمین
  Future<List<AiCoachPlanPrice>> getAllPrices() async {
    final response = await _client
        .from('ai_coach_plan_prices')
        .select()
        .order('created_at', ascending: false);

    return (response as List<dynamic>)
        .map(
          (json) => AiCoachPlanPrice.fromJson(json as Map<String, dynamic>),
        )
        .toList();
  }

  /// غیرفعال کردن نسخه قبلی همان پلن و درج نسخه جدید
  Future<AiCoachPlanPrice?> upsertActivePrice({
    required String planId,
    required String title,
    required String description,
    required int priceRial,
    required int validityDays,
    required List<String> features,
    bool isActive = true,
  }) async {
    final userId = _client.auth.currentUser?.id;

    final response = await _client
        .from('ai_coach_plan_prices')
        .insert({
          'plan_id': planId,
          'title': title,
          'description': description,
          'price_rial': priceRial,
          'validity_days': validityDays,
          'features': features,
          'is_active': isActive,
          if (userId != null) 'created_by': userId,
        })
        .select()
        .single();

    return AiCoachPlanPrice.fromJson(response);
  }
}
