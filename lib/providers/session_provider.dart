import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import '../services/user_management_service.dart';

class SessionProvider extends ChangeNotifier {
  User? _currentUser;
  String? _sessionToken;
  DateTime? _sessionExpiry;

  User? get currentUser => _currentUser;
  String? get sessionToken => _sessionToken;
  bool get hasSession =>
      _currentUser != null && _sessionToken != null && _isSessionValid();

  SessionProvider() {
    _loadSession();
  }

  bool _isSessionValid() {
    if (_sessionExpiry == null) return false;
    return DateTime.now().isBefore(_sessionExpiry!);
  }

  Future<void> _loadSession() async {
    try {
      // Initialize UserManagementService first to ensure permissions are loaded
      await UserManagementService.initialize();

      final prefs = await SharedPreferences.getInstance();
      final sessionData = prefs.getString('session');
      final sessionToken = prefs.getString('sessionToken');
      final sessionExpiry = prefs.getString('sessionExpiry');

      if (sessionData != null &&
          sessionToken != null &&
          sessionExpiry != null) {
        final expiry = DateTime.parse(sessionExpiry);
        if (DateTime.now().isBefore(expiry)) {
          _currentUser = User.fromJson(jsonDecode(sessionData));
          _sessionToken = sessionToken;
          _sessionExpiry = expiry;
          notifyListeners();
        } else {
          // Session expired
          await _clearSession();
        }
      }
    } catch (e) {
      debugPrint('Error loading session: $e');
    }
  }

  Future<void> createSession(User user, {Duration? expiry}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = DateTime.now().millisecondsSinceEpoch.toString();
      final expiryDate = DateTime.now().add(expiry ?? const Duration(days: 7));

      _currentUser = user;
      _sessionToken = token;
      _sessionExpiry = expiryDate;

      await prefs.setString('session', jsonEncode(user.toJson()));
      await prefs.setString('sessionToken', token);
      await prefs.setString('sessionExpiry', expiryDate.toIso8601String());

      notifyListeners();
    } catch (e) {
      debugPrint('Error creating session: $e');
    }
  }

  Future<void> _clearSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('session');
      await prefs.remove('sessionToken');
      await prefs.remove('sessionExpiry');

      _currentUser = null;
      _sessionToken = null;
      _sessionExpiry = null;

      notifyListeners();
    } catch (e) {
      debugPrint('Error clearing session: $e');
    }
  }

  Future<void> destroySession() async {
    await _clearSession();
  }

  Future<void> clearAllSharedPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      _currentUser = null;
      _sessionToken = null;
      _sessionExpiry = null;

      notifyListeners();
    } catch (e) {
      debugPrint('Error clearing all shared preferences: $e');
    }
  }

  Future<void> updateSession(User user) async {
    if (_currentUser != null && _currentUser!.id == user.id) {
      await createSession(user);
    }
  }
}
