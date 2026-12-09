class Tax {
  final String id;
  final String name;
  final double rate; // Percentage rate
  final String type; // 'Percentage' or 'Fixed'
  final String status; // 'Active' or 'Inactive'
  final String? description;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Tax({
    required this.id,
    required this.name,
    required this.rate,
    this.type = 'Percentage',
    this.status = 'Active',
    this.description,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'rate': rate,
      'type': type,
      'status': status,
      'description': description,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory Tax.fromJson(Map<String, dynamic> json) {
    return Tax(
      id: json['id'],
      name: json['name'],
      rate: (json['rate'] as num).toDouble(),
      type: json['type'] ?? 'Percentage',
      status: json['status'] ?? 'Active',
      description: json['description'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  Tax copyWith({
    String? id,
    String? name,
    double? rate,
    String? type,
    String? status,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Tax(
      id: id ?? this.id,
      name: name ?? this.name,
      rate: rate ?? this.rate,
      type: type ?? this.type,
      status: status ?? this.status,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
