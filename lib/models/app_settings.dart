import 'dart:math';

class AppSettings {
  /// Generate a unique permanent app ID
  static String _generateAppId() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final randomStr =
        List.generate(6, (_) => chars[Random().nextInt(chars.length)]).join();
    return 'pos_${timestamp}_$randomStr';
  }

  final String primaryColor;
  final String secondaryColor;
  final String buttonColor;
  final String backgroundColor;
  final String foregroundColor;
  final String themeMode; // 'light', 'dark', or 'system'
  final double primaryFontSize;
  final double secondaryFontSize;

  /// Sales & Billing default accounts used for auto-created vouchers/transactions.
  /// Map<route, {debitAccountId: '...', creditAccountId: '...'}>
  final Map<String, Map<String, String>> salesBillingAccountDefaults;

  // Route permissions: Map<route, Map<roleId, List<permissionType>>>
  // permissionType: 'add', 'edit', 'delete', 'view'
  final Map<String, Map<String, List<String>>> routePermissions;

  /// Database source configuration
  /// 'local' - Use local file system (default)
  /// 'api' - Use API endpoints for data
  final String databaseSourceType; // 'local' or 'api'
  final String?
      databaseLocalPath; // Custom local path (null = default lib/database)
  final String?
      databaseApiBaseUrl; // API base URL (e.g., 'https://api.example.com')
  final String? databaseApiKey; // Optional API key for authentication

  /// Unique permanent app ID used as folder name on server
  final String appId;

  AppSettings({
    this.primaryColor = '#438EB9',
    this.secondaryColor = '#87B87F',
    this.buttonColor = '#438EB9',
    this.backgroundColor = '#FFFFFF',
    this.foregroundColor = '#393939',
    this.themeMode = 'light',
    this.primaryFontSize = 14.0,
    this.secondaryFontSize = 13.0,
    Map<String, Map<String, String>>? salesBillingAccountDefaults,
    Map<String, Map<String, List<String>>>? routePermissions,
    this.databaseSourceType = 'local',
    this.databaseLocalPath,
    this.databaseApiBaseUrl,
    this.databaseApiKey,
    String? appId,
  })  : salesBillingAccountDefaults = salesBillingAccountDefaults ?? const {},
        routePermissions = routePermissions ?? const {},
        appId = appId ?? _generateAppId();

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    // Parse route permissions
    Map<String, Map<String, List<String>>> permissions = {};
    if (json['routePermissions'] != null) {
      final permsMap = json['routePermissions'] as Map<String, dynamic>;
      permsMap.forEach((route, rolePerms) {
        if (rolePerms is Map<String, dynamic>) {
          final roleMap = <String, List<String>>{};
          rolePerms.forEach((roleId, permList) {
            if (permList is List) {
              roleMap[roleId] = permList.map((e) => e.toString()).toList();
            }
          });
          permissions[route] = roleMap;
        }
      });
    }

    // Parse Sales & Billing defaults
    final Map<String, Map<String, String>> salesDefaults = {};
    final rawDefaults = json['salesBillingAccountDefaults'];
    if (rawDefaults is Map) {
      rawDefaults.forEach((route, value) {
        if (route is String && value is Map) {
          final debit = value['debitAccountId'];
          final credit = value['creditAccountId'];
          final m = <String, String>{};
          if (debit is String && debit.isNotEmpty) m['debitAccountId'] = debit;
          if (credit is String && credit.isNotEmpty) {
            m['creditAccountId'] = credit;
          }
          if (m.isNotEmpty) salesDefaults[route] = m;
        }
      });
    }

    return AppSettings(
      primaryColor: json['primaryColor'] ?? '#438EB9',
      secondaryColor: json['secondaryColor'] ?? '#87B87F',
      buttonColor: json['buttonColor'] ?? '#438EB9',
      backgroundColor: json['backgroundColor'] ?? '#FFFFFF',
      foregroundColor: json['foregroundColor'] ?? '#393939',
      themeMode: json['themeMode'] ?? 'light',
      primaryFontSize: (json['primaryFontSize'] ?? 14.0).toDouble(),
      secondaryFontSize: (json['secondaryFontSize'] ?? 13.0).toDouble(),
      salesBillingAccountDefaults: salesDefaults,
      routePermissions: permissions,
      databaseSourceType: json['databaseSourceType'] ?? 'local',
      databaseLocalPath: json['databaseLocalPath'],
      databaseApiBaseUrl: json['databaseApiBaseUrl'],
      databaseApiKey: json['databaseApiKey'],
      appId: (json['appId'] as String? ?? '').isNotEmpty
          ? json['appId'] as String
          : _generateAppId(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'primaryColor': primaryColor,
      'secondaryColor': secondaryColor,
      'buttonColor': buttonColor,
      'backgroundColor': backgroundColor,
      'foregroundColor': foregroundColor,
      'themeMode': themeMode,
      'primaryFontSize': primaryFontSize,
      'secondaryFontSize': secondaryFontSize,
      'salesBillingAccountDefaults': salesBillingAccountDefaults,
      'routePermissions': routePermissions,
      'databaseSourceType': databaseSourceType,
      'databaseLocalPath': databaseLocalPath,
      'databaseApiBaseUrl': databaseApiBaseUrl,
      'databaseApiKey': databaseApiKey,
      'appId': appId,
    };
  }

  AppSettings copyWith({
    String? primaryColor,
    String? secondaryColor,
    String? buttonColor,
    String? backgroundColor,
    String? foregroundColor,
    String? themeMode,
    double? primaryFontSize,
    double? secondaryFontSize,
    Map<String, Map<String, String>>? salesBillingAccountDefaults,
    Map<String, Map<String, List<String>>>? routePermissions,
    String? databaseSourceType,
    String? databaseLocalPath,
    String? databaseApiBaseUrl,
    String? databaseApiKey,
    String? appId,
  }) {
    return AppSettings(
      primaryColor: primaryColor ?? this.primaryColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      buttonColor: buttonColor ?? this.buttonColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      foregroundColor: foregroundColor ?? this.foregroundColor,
      themeMode: themeMode ?? this.themeMode,
      primaryFontSize: primaryFontSize ?? this.primaryFontSize,
      secondaryFontSize: secondaryFontSize ?? this.secondaryFontSize,
      salesBillingAccountDefaults:
          salesBillingAccountDefaults ?? this.salesBillingAccountDefaults,
      routePermissions: routePermissions ?? this.routePermissions,
      databaseSourceType: databaseSourceType ?? this.databaseSourceType,
      databaseLocalPath: databaseLocalPath ?? this.databaseLocalPath,
      databaseApiBaseUrl: databaseApiBaseUrl ?? this.databaseApiBaseUrl,
      databaseApiKey: databaseApiKey ?? this.databaseApiKey,
      appId: appId ?? this.appId, // Preserve existing appId, never regenerate
    );
  }
}
