class PaymentMethod {
  final String id;
  final String name;
  final String
      type; // 'Cash', 'Card', 'Bank', 'Mobile Payment', 'Check', 'Other'
  final String status; // 'Active' or 'Inactive'
  final bool isDefault;
  final String? description;
  final DateTime createdAt;
  final DateTime? updatedAt;

  PaymentMethod({
    required this.id,
    required this.name,
    required this.type,
    this.status = 'Active',
    this.isDefault = false,
    this.description,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'status': status,
      'isDefault': isDefault,
      'description': description,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory PaymentMethod.fromJson(Map<String, dynamic> json) {
    return PaymentMethod(
      id: json['id'],
      name: json['name'],
      type: json['type'],
      status: json['status'] ?? 'Active',
      isDefault: json['isDefault'] ?? false,
      description: json['description'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  PaymentMethod copyWith({
    String? id,
    String? name,
    String? type,
    String? status,
    bool? isDefault,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PaymentMethod(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      status: status ?? this.status,
      isDefault: isDefault ?? this.isDefault,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
