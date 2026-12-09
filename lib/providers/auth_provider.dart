import 'package:flutter/material.dart';
import '../services/user_management_service.dart';
import 'session_provider.dart';

class AuthProvider extends ChangeNotifier {
  SessionProvider? _sessionProvider;

  void setSessionProvider(SessionProvider sessionProvider) {
    _sessionProvider = sessionProvider;
  }

  bool get isAuthenticated => _sessionProvider?.hasSession ?? false;
  String? get username => _sessionProvider?.currentUser?.username;

  Future<bool> login(String username, String password) async {
    if (_sessionProvider == null) return false;

    try {
      // Clear all previous session data and shared preferences
      await _sessionProvider!.clearAllSharedPreferences();

      // Clear user management data (temporary storage)
      UserManagementService.clearData();

      // Initialize user management service
      await UserManagementService.initialize();

      // Validate input
      if (username.isEmpty || password.isEmpty) {
        return false;
      }

      // Check credentials against user management service
      final user = UserManagementService.getUserByUsername(username.trim());
      if (user == null) {
        return false;
      }

      // Validate password and user status
      if (user.password != password) {
        return false;
      }

      if (!user.isActive) {
        return false;
      }

      // Create new session
      await _sessionProvider!.createSession(user);
      return true;
    } catch (e) {
      debugPrint('Login error: $e');
      return false;
    }
  }

  Future<void> logout() async {
    if (_sessionProvider != null) {
      // Clear user management data (temporary storage)
      UserManagementService.clearData();
      // Destroy session
      await _sessionProvider!.destroySession();
    }
  }

  // Clear authentication state
  void clearAuth() {
    logout();
  }
}
