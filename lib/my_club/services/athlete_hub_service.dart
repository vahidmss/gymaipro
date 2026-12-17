import 'package:dio/dio.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/models/food.dart';
import 'package:gymaipro/my_club/models/athlete_hub_models.dart';

/// Unified NestJS `/athlete/hub/*` client for My Club Today Hub, PRs, Water & Custom Foods.
class AthleteHubService {
  AthleteHubService._();

  static final AthleteHubService instance = AthleteHubService._();

  Dio get _dio => ApiClient.instance.dio;

  Map<int, ExercisePrRecord>? _prCache;
  DateTime? _prCacheAt;

  Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const <String, dynamic>{};
  }

  String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<AthleteTodaySummary> getTodaySummary({DateTime? date}) async {
    final res = await _dio.get<Object?>(
      '/athlete/hub/today',
      queryParameters: date != null
          ? <String, dynamic>{'date': _isoDate(date)}
          : null,
    );
    return AthleteTodaySummary.fromJson(_asMap(res.data));
  }

  void invalidatePrCache() {
    _prCache = null;
    _prCacheAt = null;
  }

  Future<Map<int, ExercisePrRecord>> getExercisePrs({
    Iterable<int>? exerciseIds,
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        exerciseIds == null &&
        _prCache != null &&
        _prCacheAt != null &&
        now.difference(_prCacheAt!) < const Duration(minutes: 5)) {
      return _prCache!;
    }
    final idsParam = exerciseIds == null
        ? null
        : exerciseIds.where((id) => id > 0).toSet().join(',');
    final res = await _dio.get<Object?>(
      '/athlete/hub/exercise-prs',
      queryParameters: idsParam != null && idsParam.isNotEmpty
          ? <String, dynamic>{'exerciseIds': idsParam}
          : null,
    );
    final map = _asMap(res.data);
    final rawList = map['items'] as List<dynamic>? ?? const [];
    final result = <int, ExercisePrRecord>{};
    for (final item in rawList) {
      if (item is Map) {
        final rec = ExercisePrRecord.fromJson(Map<String, dynamic>.from(item));
        if (rec.exerciseId > 0) result[rec.exerciseId] = rec;
      }
    }
    if (exerciseIds == null) {
      _prCache = result;
      _prCacheAt = now;
    }
    return result;
  }

  Future<AthleteWaterToday> getWater({required DateTime date}) async {
    final res = await _dio.get<Object?>(
      '/athlete/hub/water',
      queryParameters: <String, dynamic>{'date': _isoDate(date)},
    );
    return AthleteWaterToday.fromJson(_asMap(res.data));
  }

  Future<AthleteWaterToday> upsertWater({
    required DateTime date,
    required int amountMl,
    int? targetMl,
  }) async {
    final res = await _dio.put<Object?>(
      '/athlete/hub/water',
      data: <String, dynamic>{
        'log_date': _isoDate(date),
        'amount_ml': amountMl.clamp(0, 15000),
        if (targetMl != null) 'target_ml': targetMl.clamp(500, 10000),
      },
    );
    return AthleteWaterToday.fromJson(_asMap(res.data));
  }

  Future<List<Food>> listCustomFoods() async {
    final res = await _dio.get<Object?>('/athlete/hub/custom-foods');
    if (res.data is! List) return const <Food>[];
    return (res.data! as List<dynamic>)
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => Food.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<Food> createCustomFood({
    required String name,
    required double calories,
    required double protein,
    required double carbs,
    required double fat,
    double servingSizeGrams = 100,
    String servingUnit = 'گرم',
    String category = 'شخصی',
  }) async {
    final res = await _dio.post<Object?>(
      '/athlete/hub/custom-foods',
      data: <String, dynamic>{
        'name': name.trim(),
        'category': category,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'serving_size_grams': servingSizeGrams,
        'serving_unit': servingUnit,
      },
    );
    return Food.fromJson(_asMap(res.data));
  }

  Future<void> deleteCustomFood(int id) async {
    await _dio.delete<Object?>('/athlete/hub/custom-foods/$id');
  }
}
