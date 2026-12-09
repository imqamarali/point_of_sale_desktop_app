class StockTransfer {
  final String id;
  final String reference; // e.g., 'TRF-001'
  final DateTime date;
  final String productId;
  final String fromWarehouseId;
  final String toWarehouseId;
  final int quantity;
  final TransferStatus status; // 'pending', 'completed', 'cancelled'
  final String? notes;
  final String? userId; // Who initiated the transfer
  final DateTime createdAt;
  final DateTime? updatedAt;

  StockTransfer({
    required this.id,
    required this.reference,
    required this.date,
    required this.productId,
    required this.fromWarehouseId,
    required this.toWarehouseId,
    required this.quantity,
    this.status = TransferStatus.pending,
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
      'fromWarehouseId': fromWarehouseId,
      'toWarehouseId': toWarehouseId,
      'quantity': quantity,
      'status': status.toString().split('.').last,
      'notes': notes,
      'userId': userId,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory StockTransfer.fromJson(Map<String, dynamic> json) {
    return StockTransfer(
      id: json['id'],
      reference: json['reference'],
      date: DateTime.parse(json['date']),
      productId: json['productId'],
      fromWarehouseId: json['fromWarehouseId'],
      toWarehouseId: json['toWarehouseId'],
      quantity: json['quantity'] ?? 0,
      status: TransferStatus.values.firstWhere(
        (e) => e.toString().split('.').last == json['status'],
        orElse: () => TransferStatus.pending,
      ),
      notes: json['notes'],
      userId: json['userId'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  StockTransfer copyWith({
    String? id,
    String? reference,
    DateTime? date,
    String? productId,
    String? fromWarehouseId,
    String? toWarehouseId,
    int? quantity,
    TransferStatus? status,
    String? notes,
    String? userId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StockTransfer(
      id: id ?? this.id,
      reference: reference ?? this.reference,
      date: date ?? this.date,
      productId: productId ?? this.productId,
      fromWarehouseId: fromWarehouseId ?? this.fromWarehouseId,
      toWarehouseId: toWarehouseId ?? this.toWarehouseId,
      quantity: quantity ?? this.quantity,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

enum TransferStatus {
  pending,
  completed,
  cancelled,
}
