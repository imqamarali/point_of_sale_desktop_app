import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models/app_settings.dart';
import '../services/settings_service.dart';
import 'api_client.dart';
import '../utils/app_paths.dart';

/// Central service for all database operations
/// Supports both API mode and local file mode
/// All services should use this service for data operations
class DatabaseFileService {
  static const String _databaseFolder = 'lib/database';

  // Cache for settings and database directory
  static AppSettings? _cachedSettings;
  static Directory? _cachedDatabaseDir;

  /// Get current settings (cached)
  static Future<AppSettings> _getSettings() async {
    _cachedSettings ??= await SettingsService.loadSettings();
    return _cachedSettings!;
  }

  /// Get the database directory for local file mode (desktop/mobile only)
  static Future<Directory> _getDatabaseDirectory() async {
    if (_cachedDatabaseDir != null) {
      return _cachedDatabaseDir!;
    }

    final settings = await _getSettings();
    String databasePath;

    // Use custom path if configured
    if (settings.databaseLocalPath != null &&
        settings.databaseLocalPath!.isNotEmpty) {
      databasePath = settings.databaseLocalPath!;
    } else {
      // Use default path: lib/database relative to current directory
      final currentDir = AppPaths.root;
      databasePath = '${currentDir.path}/$_databaseFolder';
    }

    final databaseDir = Directory(databasePath);
    if (!await databaseDir.exists()) {
      await databaseDir.create(recursive: true);
    }

    _cachedDatabaseDir = databaseDir;
    return databaseDir;
  }

  /// Get file path for local file mode
  static Future<File> _getLocalFile(String fileName) async {
    final dbDir = await _getDatabaseDirectory();
    return File('${dbDir.path}/$fileName');
  }

  /// Load JSON array from API or local files
  /// Returns empty list if error or not found
  static Future<List<T>> loadJsonArray<T>(
      String fileName, T Function(Map<String, dynamic>) fromJson) async {
    try {
      final settings = await _getSettings();

      // Use API if configured
      if (settings.databaseSourceType == 'api') {
        return await DatabaseApiClient.loadJsonArray<T>(
            settings, fileName, fromJson);
      }

      // Local mode: read directly from file system (desktop/mobile only)
      // On web, can't read from file system - return empty list
      if (kIsWeb) {
        return [];
      }

      try {
        final file = await _getLocalFile(fileName);
        if (!await file.exists()) {
          return [];
        }
        final contents = await file.readAsString();
        if (contents.trim().isEmpty) {
          return [];
        }
        final jsonData = json.decode(contents) as List;
        return jsonData
            .map((json) => fromJson(json as Map<String, dynamic>))
            .toList();
      } catch (e) {
        // If file not found or error, return empty list
        // This will trigger default data creation in services
        return [];
      }
    } catch (e) {
      // Return empty list if error
      return [];
    }
  }

  /// Load JSON object from API or local files
  /// Returns null if error or not found
  static Future<T?> loadJsonObject<T>(
      String fileName, T Function(Map<String, dynamic>) fromJson) async {
    try {
      final settings = await _getSettings();

      // Use API if configured
      if (settings.databaseSourceType == 'api') {
        return await DatabaseApiClient.loadJsonObject<T>(
            settings, fileName, fromJson);
      }

      // Local mode: read directly from file system (desktop/mobile only)
      // On web, can't read from file system - return null
      if (kIsWeb) {
        return null;
      }

      try {
        final file = await _getLocalFile(fileName);
        if (!await file.exists()) {
          return null;
        }
        final contents = await file.readAsString();
        if (contents.trim().isEmpty) {
          return null;
        }
        final jsonData = json.decode(contents) as Map<String, dynamic>;
        return fromJson(jsonData);
      } catch (e) {
        // If file not found or error, return null
        return null;
      }
    } catch (e) {
      // Return null if error
      return null;
    }
  }

  /// Save List<T> to API or local files
  static Future<void> saveJsonArray<T>(String fileName, List<T> data,
      Map<String, dynamic> Function(T) toJson) async {
    try {
      final settings = await _getSettings();

      // Use API if configured
      if (settings.databaseSourceType == 'api') {
        await DatabaseApiClient.saveJsonArray<T>(
            settings, fileName, data, toJson);
        return;
      }

      // Local mode: write to file system (desktop/mobile only)
      // On web, can't write to assets - skip save
      if (kIsWeb) {
        return;
      }

      // On desktop/mobile, write to file system
      final file = await _getLocalFile(fileName);
      final jsonData = json.encode(data.map((item) => toJson(item)).toList());
      await file.writeAsString(jsonData);
    } catch (e) {
      // Ignore errors silently (matching current behavior)
    }
  }

  /// Save object to API or local files
  static Future<void> saveJsonObject<T>(
      String fileName, T data, Map<String, dynamic> Function(T) toJson) async {
    try {
      final settings = await _getSettings();

      // Use API if configured
      if (settings.databaseSourceType == 'api') {
        await DatabaseApiClient.saveJsonObject<T>(
            settings, fileName, data, toJson);
        return;
      }

      // Local mode: write to file system (desktop/mobile only)
      // On web, can't write to assets - skip save
      if (kIsWeb) {
        return;
      }

      // On desktop/mobile, write to file system
      final file = await _getLocalFile(fileName);
      final jsonData = json.encode(toJson(data));
      await file.writeAsString(jsonData);
    } catch (e) {
      // Ignore errors silently (matching current behavior)
    }
  }

  /// Check if a file exists
  static Future<bool> fileExists(String fileName) async {
    try {
      final settings = await _getSettings();

      // API mode: try to load the file
      if (settings.databaseSourceType == 'api') {
        try {
          final result =
              await DatabaseApiClient.loadJsonObject<Map<String, dynamic>>(
                  settings, fileName, (json) => json);
          return result != null;
        } catch (e) {
          return false;
        }
      }

      // Local mode: check file system (desktop/mobile only)
      // On web, can't check file system - return false
      if (kIsWeb) {
        return false;
      }

      try {
        final file = await _getLocalFile(fileName);
        return await file.exists();
      } catch (e) {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  /// Read raw file contents as string
  static Future<String?> readFileContents(String fileName) async {
    try {
      final settings = await _getSettings();

      // API mode: load and convert to string
      if (settings.databaseSourceType == 'api') {
        try {
          final result =
              await DatabaseApiClient.loadJsonObject<Map<String, dynamic>>(
                  settings, fileName, (json) => json);
          if (result != null) {
            return json.encode(result);
          }
          // Try as array
          final arrayResult =
              await DatabaseApiClient.loadJsonArray<Map<String, dynamic>>(
                  settings, fileName, (json) => json);
          if (arrayResult.isNotEmpty) {
            return json.encode(arrayResult);
          }
          return null;
        } catch (e) {
          return null;
        }
      }

      // Local mode: read directly from file system (desktop/mobile only)
      // On web, can't read from file system - return null
      if (kIsWeb) {
        return null;
      }

      try {
        final file = await _getLocalFile(fileName);
        if (!await file.exists()) {
          return null;
        }
        return await file.readAsString();
      } catch (e) {
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  /// Clear the cached settings and database directory
  /// Useful for testing or configuration changes
  static void clearCache() {
    _cachedSettings = null;
    _cachedDatabaseDir = null;
  }

  static Future<Map<String, dynamic>> testConnection({
    required String apiBaseUrl,
    required String appId,
    String? apiKey,
  }) async {
    return await DatabaseApiClient.testConnection(
      apiBaseUrl: apiBaseUrl,
      appId: appId,
      apiKey: apiKey,
    );
  }
}
