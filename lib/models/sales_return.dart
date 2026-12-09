class SalesReturn {
  final String id;
  final String returnNumber; // Auto-generated
  final String originalSaleId; // Reference to POS Billing or Sales Invoice
  final String? originalSaleNumber;
  final String? customerId;
  final String? customerName;
  final List<ReturnItem> items;
  final double subtotal;
  final double discountAmount;
  final double taxAmount;
  final double totalAmount;
  final String reason;
  final String status; // Pending, Approved, Rejected, Completed
  final String? notes;
  final String? warehouseId;
  final String createdBy; // User ID
  final DateTime createdAt;
  final DateTime? updatedAt;

  SalesReturn({
    required this.id,
    required this.returnNumber,
    required this.originalSaleId,
    this.originalSaleNumber,
    this.customerId,
    this.customerName,
    required this.items,
    required this.subtotal,
    this.discountAmount = 0.0,
    this.taxAmount = 0.0,
    required this.totalAmount,
    required this.reason,
    this.status = 'Pending',
    this.notes,
    this.warehouseId,
    required this.createdBy,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'returnNumber': returnNumber,
      'originalSaleId': originalSaleId,
      'originalSaleNumber': originalSaleNumber,
      'customerId': customerId,
      'customerName': customerName,
      'items': items.map((item) => item.toJson()).toList(),
      'subtotal': subtotal,
      'discountAmount': discountAmount,
      'taxAmount': taxAmount,
      'totalAmount': totalAmount,
      'reason': reason,
      'status': status,
      'notes': notes,
      'warehouseId': warehouseId,
      'createdBy': createdBy,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory SalesReturn.fromJson(Map<String, dynamic> json) {
    return SalesReturn(
      id: json['id'],
      returnNumber: json['returnNumber'],
      originalSaleId: json['originalSaleId'],
      originalSaleNumber: json['originalSaleNumber'],
      customerId: json['customerId'],
      customerName: json['customerName'],
      items: (json['items'] as List)
          .map((item) => ReturnItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      subtotal: (json['subtotal'] as num).toDouble(),
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
      taxAmount: (json['taxAmount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['totalAmount'] as num).toDouble(),
      reason: json['reason'],
      status: json['status'] ?? 'Pending',
      notes: json['notes'],
      warehouseId: json['warehouseId'],
      createdBy: json['createdBy'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  SalesReturn copyWith({
    String? id,
    String? returnNumber,
    String? originalSaleId,
    String? originalSaleNumber,
    String? customerId,
    String? customerName,
    List<ReturnItem>? items,
    double? subtotal,
    double? discountAmount,
    double? taxAmount,
    double? totalAmount,
    String? reason,
    String? status,
    String? notes,
    String? warehouseId,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SalesReturn(
      id: id ?? this.id,
      returnNumber: returnNumber ?? this.returnNumber,
      originalSaleId: originalSaleId ?? this.originalSaleId,
      originalSaleNumber: originalSaleNumber ?? this.originalSaleNumber,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      discountAmount: discountAmount ?? this.discountAmount,
      taxAmount: taxAmount ?? this.taxAmount,
      totalAmount: totalAmount ?? this.totalAmount,
      reason: reason ?? this.reason,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      warehouseId: warehouseId ?? this.warehouseId,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class ReturnItem {
  final String productId;
  final String productName;
  final String productSku;
  final double unitPrice;
  final int quantity;
  final double total;

  ReturnItem({
    required this.productId,
    required this.productName,
    required this.productSku,
    required this.unitPrice,
    required this.quantity,
    required this.total,
  });

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      'productName': productName,
      'productSku': productSku,
      'unitPrice': unitPrice,
      'quantity': quantity,
      'total': total,
    };
  }

  factory ReturnItem.fromJson(Map<String, dynamic> json) {
    return ReturnItem(
      productId: json['productId'],
      productName: json['productName'],
      productSku: json['productSku'],
      unitPrice: (json['unitPrice'] as num).toDouble(),
      quantity: json['quantity'] as int,
      total: (json['total'] as num).toDouble(),
    );
  }
}
