import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../models/system_configuration.dart';
import 'activity_log_service.dart';

// Conditional import for non-web platforms
import 'dart:io' if (dart.library.html) 'settings_service_stub.dart' as io;
import '../utils/app_paths.dart';

class SettingsService {
  static const String _settingsFileName = 'settings.json';
  static const String _systemConfigFileName = 'system_configuration.json';
  static const String _databaseFolder = 'database';

  static List<SystemConfiguration> _systemConfigurations = [];

  // Get the database directory (same as other services) - only for non-web
  static Future<io.Directory?> _getDatabaseDirectory() async {
    if (kIsWeb) return null;
    final currentDir = io.Directory(AppPaths.rootPath);
    final databaseDir = io.Directory('${currentDir.path}/lib/$_databaseFolder');
    if (!await databaseDir.exists()) {
      await databaseDir.create(recursive: true);
    }
    return databaseDir;
  }

  // Get the settings file path - only for non-web
  static Future<io.File?> _getSettingsFile() async {
    if (kIsWeb) return null;
    final dbDir = await _getDatabaseDirectory();
    if (dbDir == null) return null;
    return io.File('${dbDir.path}/$_settingsFileName');
  }

  // Get the system configuration file path - only for non-web
  static Future<io.File?> _getSystemConfigFile() async {
    if (kIsWeb) return null;
    final dbDir = await _getDatabaseDirectory();
    if (dbDir == null) return null;
    return io.File('${dbDir.path}/$_systemConfigFileName');
  }

  // Load settings from JSON file or SharedPreferences (web)
  static Future<AppSettings> loadSettings() async {
    try {
      if (kIsWeb) {
        // Use SharedPreferences for web
        final prefs = await SharedPreferences.getInstance();
        final settingsJson = prefs.getString('app_settings');
        if (settingsJson != null) {
          final jsonData = json.decode(settingsJson);
          final settings = AppSettings.fromJson(jsonData);

          // Ensure appId exists
          final appId = jsonData['appId'] as String?;
          if (appId == null || appId.isEmpty) {
            await saveSettings(settings);
          }

          return settings;
        }
      } else {
        // Use file I/O for desktop/mobile
        final file = await _getSettingsFile();
        if (file != null && await file.exists()) {
          final contents = await file.readAsString();
          final jsonData = json.decode(contents);
          final settings = AppSettings.fromJson(jsonData);

          // Ensure appId exists and is saved (migration for old settings files)
          final appId = jsonData['appId'] as String?;
          if (appId == null || appId.isEmpty) {
            await saveSettings(settings); // Save with generated appId
          }

          return settings;
        }
      }
    } catch (e) {
      // Return default settings if loading fails
      print('Error loading settings: $e');
    }

    // Return default settings if file doesn't exist or error occurs
    final defaultSettings = AppSettings();
    // Save default settings
    await saveSettings(defaultSettings);
    return defaultSettings;
  }

  // Save settings to JSON file or SharedPreferences (web)
  static Future<void> saveSettings(AppSettings settings) async {
    try {
      if (kIsWeb) {
        // Use SharedPreferences for web
        final prefs = await SharedPreferences.getInstance();
        final settingsJson = json.encode(settings.toJson());
        await prefs.setString('app_settings', settingsJson);
      } else {
        // Use file I/O for desktop/mobile
        final file = await _getSettingsFile();
        if (file != null) {
          final settingsJson = json.encode(settings.toJson());
          await file.writeAsString(settingsJson);
        }
      }
    } catch (e) {
      debugPrint('Failed to save settings: $e');
      // Don't throw on web - just log the error
      if (!kIsWeb) {
        throw Exception('Failed to save settings: $e');
      }
    }
  }

  // Get settings as JSON string
  static Future<String> getSettingsAsJson() async {
    final settings = await loadSettings();
    return json.encode(settings.toJson());
  }

  // Get the file path (for debugging) - only for non-web
  static Future<String> getSettingsFilePath() async {
    if (kIsWeb) {
      return 'Web: SharedPreferences';
    }
    final file = await _getSettingsFile();
    return file?.path ?? 'Unknown';
  }

  // System Configuration Methods
  static Future<void> initializeSystemConfiguration() async {
    try {
      if (kIsWeb) {
        // Use SharedPreferences for web
        final prefs = await SharedPreferences.getInstance();
        final configJson = prefs.getString('system_configurations');
        if (configJson != null) {
          final jsonData = json.decode(configJson) as List<dynamic>;
          _systemConfigurations = jsonData
              .map((item) =>
                  SystemConfiguration.fromJson(item as Map<String, dynamic>))
              .toList();
        } else {
          // Create default USD currency
          final defaultConfig = SystemConfiguration(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            currencyCode: 'USD',
            currencySymbol: '\$',
            currencyName: 'US Dollar',
            isDefault: true,
            createdAt: DateTime.now(),
          );
          _systemConfigurations = [defaultConfig];
          await _saveSystemConfigurations();
        }
      } else {
        // Use file I/O for desktop/mobile
        final file = await _getSystemConfigFile();
        if (file != null && await file.exists()) {
          final contents = await file.readAsString();
          final jsonData = json.decode(contents) as List<dynamic>;
          _systemConfigurations = jsonData
              .map((item) =>
                  SystemConfiguration.fromJson(item as Map<String, dynamic>))
              .toList();
        } else {
          // Create default USD currency
          final defaultConfig = SystemConfiguration(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            currencyCode: 'USD',
            currencySymbol: '\$',
            currencyName: 'US Dollar',
            isDefault: true,
            createdAt: DateTime.now(),
          );
          _systemConfigurations = [defaultConfig];
          await _saveSystemConfigurations();
        }
      }
    } catch (e) {
      debugPrint('Error initializing system configuration: $e');
      // If error, create default USD currency
      final defaultConfig = SystemConfiguration(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        currencyCode: 'USD',
        currencySymbol: '\$',
        currencyName: 'US Dollar',
        isDefault: true,
        createdAt: DateTime.now(),
      );
      _systemConfigurations = [defaultConfig];
      await _saveSystemConfigurations();
    }
  }

  static Future<void> _saveSystemConfigurations() async {
    try {
      if (kIsWeb) {
        // Use SharedPreferences for web
        final prefs = await SharedPreferences.getInstance();
        final jsonData = json.encode(
          _systemConfigurations.map((config) => config.toJson()).toList(),
        );
        await prefs.setString('system_configurations', jsonData);
      } else {
        // Use file I/O for desktop/mobile
        final file = await _getSystemConfigFile();
        if (file != null) {
          final jsonData = json.encode(
            _systemConfigurations.map((config) => config.toJson()).toList(),
          );
          await file.writeAsString(jsonData);
        }
      }
    } catch (e) {
      debugPrint('Failed to save system configurations: $e');
      // Don't throw on web - just log the error
      if (!kIsWeb) {
        throw Exception('Failed to save system configurations: $e');
      }
    }
  }

  static List<SystemConfiguration> getSystemConfigurations() {
    return List.from(_systemConfigurations);
  }

  static SystemConfiguration? getDefaultCurrency() {
    try {
      return _systemConfigurations.firstWhere(
        (config) => config.isDefault,
        orElse: () => _systemConfigurations.isNotEmpty
            ? _systemConfigurations.first
            : SystemConfiguration(
                id: '',
                currencyCode: 'USD',
                currencySymbol: '\$',
                currencyName: 'US Dollar',
                isDefault: true,
                createdAt: DateTime.now(),
              ),
      );
    } catch (e) {
      return _systemConfigurations.isNotEmpty
          ? _systemConfigurations.first
          : null;
    }
  }

  static String getCurrencySymbol() {
    final defaultCurrency = getDefaultCurrency();
    return defaultCurrency?.currencySymbol ?? '\$';
  }

  static Future<void> createSystemConfiguration(
    SystemConfiguration config, {
    String? userId,
  }) async {
    _systemConfigurations.add(config);
    await _saveSystemConfigurations();

    if (userId != null) {
      await ActivityLogService.log(
        userId: userId,
        module: 'Settings',
        action: 'create',
        entityType: 'system_configuration',
        entityId: config.id,
        details:
            'Created currency: ${config.currencyName} (${config.currencyCode})',
      );
    }
  }

  static Future<void> setDefaultCurrency(
    String configId, {
    String? userId,
  }) async {
    // Remove default from all
    _systemConfigurations = _systemConfigurations.map((config) {
      return config.copyWith(isDefault: config.id == configId);
    }).toList();
    await _saveSystemConfigurations();

    final config = _systemConfigurations.firstWhere(
      (c) => c.id == configId,
    );

    if (userId != null) {
      await ActivityLogService.log(
        userId: userId,
        module: 'Settings',
        action: 'update',
        entityType: 'system_configuration',
        entityId: configId,
        details:
            'Set default currency: ${config.currencyName} (${config.currencyCode})',
      );
    }
  }

  static Future<void> deleteSystemConfiguration(
    String configId, {
    String? userId,
  }) async {
    final config = _systemConfigurations.firstWhere(
      (c) => c.id == configId,
    );

    if (config.isDefault && _systemConfigurations.length > 1) {
      throw Exception('Cannot delete default currency');
    }

    _systemConfigurations.removeWhere((c) => c.id == configId);
    await _saveSystemConfigurations();

    if (userId != null) {
      await ActivityLogService.log(
        userId: userId,
        module: 'Settings',
        action: 'delete',
        entityType: 'system_configuration',
        entityId: configId,
        details:
            'Deleted currency: ${config.currencyName} (${config.currencyCode})',
      );
    }
  }
}
