class LoyaltyProgram {
  final String id;
  final String name;
  final String? description;
  final double pointsPerDollar;
  final double redeemRate; // Points required per dollar
  final bool isActive;
  final DateTime createdAt;
  final DateTime? updatedAt;

  LoyaltyProgram({
    required this.id,
    required this.name,
    this.description,
    this.pointsPerDollar = 1.0,
    this.redeemRate = 100.0,
    this.isActive = true,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'pointsPerDollar': pointsPerDollar,
      'redeemRate': redeemRate,
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory LoyaltyProgram.fromJson(Map<String, dynamic> json) {
    return LoyaltyProgram(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      pointsPerDollar: (json['pointsPerDollar'] as num?)?.toDouble() ?? 1.0,
      redeemRate: (json['redeemRate'] as num?)?.toDouble() ?? 100.0,
      isActive: json['isActive'] as bool? ?? true,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
    );
  }

  LoyaltyProgram copyWith({
    String? id,
    String? name,
    String? description,
    double? pointsPerDollar,
    double? redeemRate,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LoyaltyProgram(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      pointsPerDollar: pointsPerDollar ?? this.pointsPerDollar,
      redeemRate: redeemRate ?? this.redeemRate,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
