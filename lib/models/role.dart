class Role {
  final String id;
  final String name;
  final String? description;
  final List<String> permissionIds;
  // Map<route, Map<permissionType, bool>>
  // permissionType: view, add, edit, delete, pdf, download
  final Map<String, Map<String, bool>> routePermissions;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Role({
    required this.id,
    required this.name,
    this.description,
    this.permissionIds = const [],
    this.routePermissions = const {},
    this.isActive = true,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'permissionIds': permissionIds,
      'routePermissions': routePermissions,
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory Role.fromJson(Map<String, dynamic> json) {
    final rpRaw = json['routePermissions'];
    final Map<String, Map<String, bool>> rp = {};
    if (rpRaw is Map) {
      rpRaw.forEach((route, perms) {
        if (route is String && perms is Map) {
          final p = <String, bool>{};
          perms.forEach((k, v) {
            if (k is String) p[k] = v == true;
          });
          rp[route] = p;
        }
      });
    }
    return Role(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      permissionIds: List<String>.from(json['permissionIds'] ?? []),
      routePermissions: rp,
      isActive: json['isActive'] ?? true,
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  Role copyWith({
    String? id,
    String? name,
    String? description,
    List<String>? permissionIds,
    Map<String, Map<String, bool>>? routePermissions,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Role(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      permissionIds: permissionIds ?? this.permissionIds,
      routePermissions: routePermissions ?? this.routePermissions,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
