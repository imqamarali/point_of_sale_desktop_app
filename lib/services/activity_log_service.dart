import '../models/activity_log.dart';
import '../server/database_file_service.dart';

class ActivityLogService {
  // In-memory storage
  static List<ActivityLog> _logs = [];

  static bool _initialized = false;
  static const String _logsFileName = 'activity_logs.json';

  // Load logs from file using DatabaseFileService
  static Future<List<ActivityLog>> _loadLogsFromFile() async {
    return await DatabaseFileService.loadJsonArray<ActivityLog>(
      _logsFileName,
      (json) => ActivityLog.fromJson(json),
    );
  }

  // Save logs to file using DatabaseFileService - preserves all logs permanently
  static Future<void> _saveLogsToFile() async {
    try {
      await DatabaseFileService.saveJsonArray<ActivityLog>(
        _logsFileName,
        _logs,
        (log) => log.toJson(),
      );
    } catch (e) {
      // Log error - logs are critical and should be saved
      // Don't fail silently, but also don't crash the app
      print('Error saving activity logs: $e');
      // Logs remain in memory (_logs) so they won't be lost
      // Next save attempt or restart will try again
    }
  }

  // Initialize - loads existing logs from file (only loads once, preserves all existing logs)
  static Future<void> initialize() async {
    if (_initialized) return;

    // Always load existing logs from file - never clear or reset
    // This ensures logs persist across app restarts
    final loadedLogs = await _loadLogsFromFile();
    _logs =
        loadedLogs; // Always use logs from file, preserving all existing data

    _initialized = true;
  }

  // Ensure initialized before operations
  static Future<void> _ensureInitialized() async {
    if (!_initialized) {
      await initialize();
    }
  }

  // Get all logs - ensures service is initialized first
  static Future<List<ActivityLog>> getAllLogs() async {
    await _ensureInitialized();
    return List.unmodifiable(_logs);
  }

  // Synchronous version (for backward compatibility)
  static List<ActivityLog> getAllLogsSync() {
    if (!_initialized) {
      // Try to load synchronously if possible, but this is not recommended
      // Callers should use getAllLogs() instead
      return List.unmodifiable(_logs);
    }
    return List.unmodifiable(_logs);
  }

  // Get logs by module - ensures service is initialized first
  static Future<List<ActivityLog>> getLogsByModule(String module) async {
    await _ensureInitialized();
    return _logs.where((log) => log.module == module).toList();
  }

  // Get logs by user - ensures service is initialized first
  static Future<List<ActivityLog>> getLogsByUser(String userId) async {
    await _ensureInitialized();
    return _logs.where((log) => log.userId == userId).toList();
  }

  // Get logs by entity type - ensures service is initialized first
  static Future<List<ActivityLog>> getLogsByEntityType(
      String entityType) async {
    await _ensureInitialized();
    return _logs.where((log) => log.entityType == entityType).toList();
  }

  // Get recent logs (last N logs) - ensures service is initialized first
  static Future<List<ActivityLog>> getRecentLogs(int count) async {
    await _ensureInitialized();
    final sortedLogs = List<ActivityLog>.from(_logs)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return sortedLogs.take(count).toList();
  }

  // Add a new log - ensures service is initialized and preserves existing logs
  static Future<void> addLog(ActivityLog log) async {
    await _ensureInitialized();

    // Add the new log to existing logs
    _logs.add(log);

    // Keep only last 10000 logs to prevent file from growing too large
    // Sort by timestamp (newest first) and keep only the most recent
    if (_logs.length > 10000) {
      _logs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      _logs = _logs.take(10000).toList();
    }

    // Always save to file immediately to preserve logs
    await _saveLogsToFile();
  }

  // Create and add a log (convenience method) - ensures service is initialized first
  static Future<void> log({
    required String userId,
    String? userName,
    required String module,
    required String action,
    required String entityType,
    String? entityId,
    String? entityName,
    String? details,
    Map<String, dynamic>? changes,
    String? ipAddress,
  }) async {
    await _ensureInitialized();

    final log = ActivityLog(
      id: 'log_${DateTime.now().millisecondsSinceEpoch}',
      userId: userId,
      userName: userName,
      module: module,
      action: action,
      entityType: entityType,
      entityId: entityId,
      entityName: entityName,
      details: details,
      changes: changes,
      ipAddress: ipAddress,
      timestamp: DateTime.now(),
    );
    await addLog(log);
  }

  // Clear all logs
  static Future<void> clearAllLogs() async {
    _logs.clear();
    await _saveLogsToFile();
  }

  // Clear logs by module
  static Future<void> clearLogsByModule(String module) async {
    _logs.removeWhere((log) => log.module == module);
    await _saveLogsToFile();
  }

  // Delete old logs (older than specified days)
  static Future<void> deleteOldLogs(int days) async {
    final cutoffDate = DateTime.now().subtract(Duration(days: days));
    _logs.removeWhere((log) => log.timestamp.isBefore(cutoffDate));
    await _saveLogsToFile();
  }
}
