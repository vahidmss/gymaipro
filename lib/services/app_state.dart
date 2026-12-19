import 'package:flutter/foundation.dart';
import 'package:gymaipro/auth/services/auth_state_service.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/profile/models/user_profile.dart';
import 'package:gymaipro/services/simple_profile_service.dart';

class AppState extends ChangeNotifier {
  factory AppState() {
    return _instance;
  }

  AppState._internal();
  static final AppState _instance = AppState._internal();

  bool _isLoading = false;
  User? _currentUser;
  UserProfile? _userProfile;

  bool get isLoading => _isLoading;
  User? get currentUser => _currentUser;
  UserProfile? get userProfile => _userProfile;

  void setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  Future<void> loadUserProfile() async {
    setLoading(true);
    try {
      _currentUser = GymBackend.instance.client.auth.currentUser;
      if (_currentUser != null) {
        final profile = await SimpleProfileService.getCurrentProfile();
        if (profile != null) {
          _userProfile = UserProfile.fromJson(profile);
        }
      }
    } catch (e) {
      debugPrint('Error loading user profile: $e');
    } finally {
      setLoading(false);
    }
  }

  Future<void> logout() async {
    setLoading(true);
    try {
      await AuthStateService().clearAuthState();
      _currentUser = null;
      _userProfile = null;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error logging out: $e');
      }
    } finally {
      setLoading(false);
    }
  }

  Future<void> updateProfile(Map<String, dynamic> data) async {
    setLoading(true);
    try {
      final success = await SimpleProfileService.updateProfile(data);
      if (success) {
        await loadUserProfile();
      }
    } catch (e) {
      debugPrint('Error updating profile: $e');
      rethrow;
    } finally {
      setLoading(false);
    }
  }
}
