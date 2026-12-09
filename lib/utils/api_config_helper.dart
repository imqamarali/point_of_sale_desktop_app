import '../services/settings_service.dart';
import '../providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Helper class to configure API settings
class ApiConfigHelper {
  /// Configure the app to use the API server
  ///
  /// [apiBaseUrl] - API server URL (e.g., 'http://localhost:8000')
  /// [appId] - Your app ID (if null, will use existing or generate new)
  /// [apiKey] - Optional API key (leave null if not configured)
  static Future<void> configureApi({
    required String apiBaseUrl,
    String? appId,
    String? apiKey,
  }) async {
    try {
      // Load current settings
      final currentSettings = await SettingsService.loadSettings();

      // Use existing appId if not provided
      final finalAppId = appId ?? currentSettings.appId;

      // Create updated settings with API configuration
      final updatedSettings = currentSettings.copyWith(
        databaseSourceType: 'api',
        databaseApiBaseUrl: apiBaseUrl,
        databaseApiKey: apiKey,
        appId: finalAppId, // Preserve existing appId
      );

      // Save settings
      await SettingsService.saveSettings(updatedSettings);

      print('✅ API configuration saved successfully!');
      print('   API Base URL: $apiBaseUrl');
      print('   App ID: $finalAppId');
      print('   API Key: ${apiKey ?? "Not configured"}');
    } catch (e) {
      print('❌ Error configuring API: $e');
      rethrow;
    }
  }

  /// Configure API from BuildContext (for use in UI)
  static Future<void> configureApiFromContext(
    BuildContext context, {
    required String apiBaseUrl,
    String? appId,
    String? apiKey,
  }) async {
    try {
      final settingsProvider =
          Provider.of<SettingsProvider>(context, listen: false);

      // Load current settings
      final currentSettings = settingsProvider.settings;

      // Use existing appId if not provided
      final finalAppId = appId ?? currentSettings.appId;

      // Create updated settings with API configuration
      final updatedSettings = currentSettings.copyWith(
        databaseSourceType: 'api',
        databaseApiBaseUrl: apiBaseUrl,
        databaseApiKey: apiKey,
        appId: finalAppId,
      );

      // Update through provider (which saves automatically)
      await settingsProvider.updateSettings(updatedSettings);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('API configuration saved successfully!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error configuring API: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      rethrow;
    }
  }

  /// Quick setup: Configure API with default localhost settings
  static Future<void> quickSetupLocalhost({
    String? appId,
    String? apiKey,
  }) async {
    await configureApi(
      apiBaseUrl: 'http://localhost:8000',
      appId: appId,
      apiKey: apiKey,
    );
  }
}
