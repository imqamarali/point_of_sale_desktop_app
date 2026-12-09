class AccountCategory {
  final String id;
  final String name;
  final String code;
  final String groupId; // Reference to AccountGroup
  final String? description;
  final int displayOrder;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? updatedAt;

  AccountCategory({
    required this.id,
    required this.name,
    required this.code,
    required this.groupId,
    this.description,
    this.displayOrder = 0,
    this.isActive = true,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'code': code,
      'groupId': groupId,
      'description': description,
      'displayOrder': displayOrder,
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory AccountCategory.fromJson(Map<String, dynamic> json) {
    return AccountCategory(
      id: json['id'],
      name: json['name'],
      code: json['code'],
      groupId: json['groupId'],
      description: json['description'],
      displayOrder: json['displayOrder'] ?? 0,
      isActive: json['isActive'] ?? true,
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  AccountCategory copyWith({
    String? id,
    String? name,
    String? code,
    String? groupId,
    String? description,
    int? displayOrder,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AccountCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      groupId: groupId ?? this.groupId,
      description: description ?? this.description,
      displayOrder: displayOrder ?? this.displayOrder,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
