class SystemConfiguration {
  final String id;
  final String currencyCode; // e.g., 'USD', 'EUR', 'GBP'
  final String currencySymbol; // e.g., '$', '€', '£'
  final String currencyName; // e.g., 'US Dollar', 'Euro', 'British Pound'
  final bool isDefault;
  final DateTime createdAt;
  final DateTime? updatedAt;

  SystemConfiguration({
    required this.id,
    required this.currencyCode,
    required this.currencySymbol,
    required this.currencyName,
    this.isDefault = false,
    required this.createdAt,
    this.updatedAt,
  });

  factory SystemConfiguration.fromJson(Map<String, dynamic> json) {
    return SystemConfiguration(
      id: json['id'] as String,
      currencyCode: json['currencyCode'] as String,
      currencySymbol: json['currencySymbol'] as String,
      currencyName: json['currencyName'] as String,
      isDefault: json['isDefault'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'currencyCode': currencyCode,
      'currencySymbol': currencySymbol,
      'currencyName': currencyName,
      'isDefault': isDefault,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  SystemConfiguration copyWith({
    String? id,
    String? currencyCode,
    String? currencySymbol,
    String? currencyName,
    bool? isDefault,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SystemConfiguration(
      id: id ?? this.id,
      currencyCode: currencyCode ?? this.currencyCode,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      currencyName: currencyName ?? this.currencyName,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
