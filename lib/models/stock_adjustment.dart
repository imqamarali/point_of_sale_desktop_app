class StockAdjustment {
  final String id;
  final String reference; // e.g., 'ADJ-001'
  final DateTime date;
  final String productId;
  final String? warehouseId;
  final AdjustmentType type; // 'increase' or 'decrease'
  final int quantity;
  final String reason;
  final String? notes;
  final String? userId; // Who made the adjustment
  final DateTime createdAt;
  final DateTime? updatedAt;

  StockAdjustment({
    required this.id,
    required this.reference,
    required this.date,
    required this.productId,
    this.warehouseId,
    required this.type,
    required this.quantity,
    required this.reason,
    this.notes,
    this.userId,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'reference': reference,
      'date': date.toIso8601String(),
      'productId': productId,
      'warehouseId': warehouseId,
      'type': type.toString().split('.').last,
      'quantity': quantity,
      'reason': reason,
      'notes': notes,
      'userId': userId,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory StockAdjustment.fromJson(Map<String, dynamic> json) {
    return StockAdjustment(
      id: json['id'],
      reference: json['reference'],
      date: DateTime.parse(json['date']),
      productId: json['productId'],
      warehouseId: json['warehouseId'],
      type: AdjustmentType.values.firstWhere(
        (e) => e.toString().split('.').last == json['type'],
        orElse: () => AdjustmentType.increase,
      ),
      quantity: json['quantity'] ?? 0,
      reason: json['reason'] ?? '',
      notes: json['notes'],
      userId: json['userId'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  StockAdjustment copyWith({
    String? id,
    String? reference,
    DateTime? date,
    String? productId,
    String? warehouseId,
    AdjustmentType? type,
    int? quantity,
    String? reason,
    String? notes,
    String? userId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StockAdjustment(
      id: id ?? this.id,
      reference: reference ?? this.reference,
      date: date ?? this.date,
      productId: productId ?? this.productId,
      warehouseId: warehouseId ?? this.warehouseId,
      type: type ?? this.type,
      quantity: quantity ?? this.quantity,
      reason: reason ?? this.reason,
      notes: notes ?? this.notes,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

enum AdjustmentType {
  increase,
  decrease,
}
