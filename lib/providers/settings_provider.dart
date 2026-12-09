import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../services/settings_service.dart';
import '../services/user_management_service.dart';
import '../server/database_file_service.dart';

class SettingsProvider extends ChangeNotifier {
  AppSettings _settings = AppSettings();
  bool _isLoading = false;

  AppSettings get settings => _settings;
  bool get isLoading => _isLoading;

  SettingsProvider() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    _isLoading = true;
    notifyListeners();

    try {
      _settings = await SettingsService.loadSettings();

      // Don't auto-configure - let user choose between API and Local Files
      // The default is 'local' which uses lib/database files

      // Load permissions into UserManagementService
      await UserManagementService.loadPermissionsFromSettings();
    } catch (e) {
      debugPrint('Error loading settings: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateSettings(AppSettings newSettings) async {
    _settings = newSettings;
    notifyListeners();

    try {
      await SettingsService.saveSettings(_settings);
      // Clear database file service cache when settings change
      // This ensures the new database source type is used immediately
      DatabaseFileService.clearCache();
    } catch (e) {
      debugPrint('Error saving settings: $e');
      rethrow;
    }
  }

  // Helper methods to convert hex string to Color
  Color getPrimaryColor() {
    return _hexToColor(_settings.primaryColor);
  }

  Color getSecondaryColor() {
    return _hexToColor(_settings.secondaryColor);
  }

  Color getButtonColor() {
    return _hexToColor(_settings.buttonColor);
  }

  Color getBackgroundColor() {
    return _hexToColor(_settings.backgroundColor);
  }

  Color getForegroundColor() {
    return _hexToColor(_settings.foregroundColor);
  }

  ThemeMode getThemeMode() {
    switch (_settings.themeMode) {
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
      case 'light':
      default:
        return ThemeMode.light;
    }
  }

  Color _hexToColor(String hexString) {
    final hexCode = hexString.replaceAll('#', '');
    if (hexCode.length == 6) {
      return Color(int.parse('FF$hexCode', radix: 16));
    } else if (hexCode.length == 8) {
      return Color(int.parse(hexCode, radix: 16));
    }
    return const Color(0xFF10A37F); // Default color if parsing fails
  }
}
