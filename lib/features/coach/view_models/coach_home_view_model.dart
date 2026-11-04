import 'package:flutter/foundation.dart';
import 'package:gymaipro/core/user_facing_error.dart';
import 'package:gymaipro/features/coach/application/coach_facade.dart';
import 'package:gymaipro/features/coach/presentation/state/coach_home_state.dart';
import 'package:gymaipro/features/product_experience/calendar_day.dart';
import 'package:gymaipro/features/product_experience/product_analytics.dart';
import 'package:gymaipro/features/product_experience/product_copy.dart';

/// ViewModel for CoachHomeScreen.
class CoachHomeViewModel extends ChangeNotifier {
  CoachHomeViewModel({
    CoachFacade? facade,
    CoachHomeState initialState = const CoachHomeState.loading(),
  }) : _facade = facade,
       _state = initialState;

  final CoachFacade? _facade;
  CoachHomeState _state;
  bool _loaded = false;
  String? _loadedForDateKey;
  bool _isDisposed = false;
  int _fetchToken = 0;

  CoachHomeState get state => _state;

  @override
  void dispose() {
    _isDisposed = true;
    _fetchToken++;
    super.dispose();
  }

  Future<void> load() async {
    if (_isDisposed) return;
    final today = CalendarDay.dateKey(DateTime.now());
    // Same calendar day + already loaded → skip. New day → force reload.
    if (_loaded && _loadedForDateKey == today) return;
    _loaded = true;
    _loadedForDateKey = today;
    await _fetch();
  }

  /// Soft refresh when app resumes: only reloads if the calendar day changed.
  Future<void> ensureFreshForToday() async {
    if (_isDisposed) return;
    final today = CalendarDay.dateKey(DateTime.now());
    if (_loadedForDateKey == today && _loaded) return;
    await refresh();
  }

  Future<void> refresh() async {
    if (_isDisposed) return;
    _loaded = false;
    _loadedForDateKey = null;
    await load();
  }

  Future<CoachQuickActionResult> runQuickAction(CoachQuickAction action) async {
    if (_isDisposed) {
      return const CoachQuickActionResult(message: '');
    }
    if (action.id == 'review_program' || action.id == 'review') {
      ProductAnalytics.track(ProductAnalyticsEvent.reviewUsed);
    } else if (action.id == 'modify_program' || action.id == 'modify') {
      ProductAnalytics.track(ProductAnalyticsEvent.modifyUsed);
    }
    final result = await (_facade ?? CoachFacade()).runQuickAction(action.id);
    if (_isDisposed) return result;
    _setState(
      _state.copyWith(
        explainability: CoachExplainabilityItem(
          question: ProductCopy.mySuggestion,
          reasons: <String>[result.message],
        ),
      ),
    );
    return result;
  }

  Future<void> _fetch() async {
    if (_isDisposed) return;
    final token = ++_fetchToken;
    _setState(const CoachHomeState.loading());
    try {
      final result = await (_facade ?? CoachFacade()).load();
      if (_isDisposed || token != _fetchToken) return;
      ProductAnalytics.track(ProductAnalyticsEvent.coachHomeOpened);
      _setState(result.state);
    } on Object catch (error) {
      if (_isDisposed || token != _fetchToken) return;
      _setState(
        CoachHomeState.error(
          UserFacingError.message(
            error,
            fallback: 'اطلاعات مربی دریافت نشد؛ دوباره تلاش کن',
          ),
        ),
      );
    }
  }

  void _setState(CoachHomeState state) {
    if (_isDisposed) return;
    _state = state;
    notifyListeners();
  }
}
