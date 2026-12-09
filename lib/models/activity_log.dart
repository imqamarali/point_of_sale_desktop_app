class ActivityLog {
  final String id;
  final String userId;
  final String? userName;
  final String module; // e.g., 'Users & Access Control', 'Inventory Management'
  final String action; // e.g., 'Created', 'Updated', 'Deleted', 'Viewed'
  final String entityType; // e.g., 'User', 'Role', 'Product', 'Category'
  final String? entityId;
  final String? entityName;
  final String? details; // Additional details about the action
  final Map<String, dynamic>? changes; // For update actions, store what changed
  final String? ipAddress;
  final DateTime timestamp;

  ActivityLog({
    required this.id,
    required this.userId,
    this.userName,
    required this.module,
    required this.action,
    required this.entityType,
    this.entityId,
    this.entityName,
    this.details,
    this.changes,
    this.ipAddress,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'module': module,
      'action': action,
      'entityType': entityType,
      'entityId': entityId,
      'entityName': entityName,
      'details': details,
      'changes': changes,
      'ipAddress': ipAddress,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory ActivityLog.fromJson(Map<String, dynamic> json) {
    return ActivityLog(
      id: json['id'],
      userId: json['userId'],
      userName: json['userName'],
      module: json['module'],
      action: json['action'],
      entityType: json['entityType'],
      entityId: json['entityId'],
      entityName: json['entityName'],
      details: json['details'],
      changes: json['changes'] != null
          ? Map<String, dynamic>.from(json['changes'])
          : null,
      ipAddress: json['ipAddress'],
      timestamp: DateTime.parse(json['timestamp']),
    );
  }

  ActivityLog copyWith({
    String? id,
    String? userId,
    String? userName,
    String? module,
    String? action,
    String? entityType,
    String? entityId,
    String? entityName,
    String? details,
    Map<String, dynamic>? changes,
    String? ipAddress,
    DateTime? timestamp,
  }) {
    return ActivityLog(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      module: module ?? this.module,
      action: action ?? this.action,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      entityName: entityName ?? this.entityName,
      details: details ?? this.details,
      changes: changes ?? this.changes,
      ipAddress: ipAddress ?? this.ipAddress,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}
