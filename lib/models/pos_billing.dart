class PosBilling {
  final String id;
  final String saleNumber; // Auto-generated
  final String? customerId;
  final String? customerName;
  final List<SaleItem> items;
  final double subtotal;
  final double taxAmount;
  final double discountAmount;
  final double totalAmount;
  final String paymentMethod; // Cash, Card, Mobile Payment, etc.
  final String? paymentReference;
  final String status; // Completed, Pending, Cancelled
  final String? notes;
  final String? warehouseId;
  final String createdBy; // User ID
  final DateTime createdAt;
  final DateTime? updatedAt;

  PosBilling({
    required this.id,
    required this.saleNumber,
    this.customerId,
    this.customerName,
    required this.items,
    required this.subtotal,
    this.taxAmount = 0.0,
    this.discountAmount = 0.0,
    required this.totalAmount,
    required this.paymentMethod,
    this.paymentReference,
    this.status = 'Completed',
    this.notes,
    this.warehouseId,
    required this.createdBy,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'saleNumber': saleNumber,
      'customerId': customerId,
      'customerName': customerName,
      'items': items.map((item) => item.toJson()).toList(),
      'subtotal': subtotal,
      'taxAmount': taxAmount,
      'discountAmount': discountAmount,
      'totalAmount': totalAmount,
      'paymentMethod': paymentMethod,
      'paymentReference': paymentReference,
      'status': status,
      'notes': notes,
      'warehouseId': warehouseId,
      'createdBy': createdBy,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory PosBilling.fromJson(Map<String, dynamic> json) {
    return PosBilling(
      id: json['id'],
      saleNumber: json['saleNumber'],
      customerId: json['customerId'],
      customerName: json['customerName'],
      items: (json['items'] as List)
          .map((item) => SaleItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      subtotal: (json['subtotal'] as num).toDouble(),
      taxAmount: (json['taxAmount'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['totalAmount'] as num).toDouble(),
      paymentMethod: json['paymentMethod'],
      paymentReference: json['paymentReference'],
      status: json['status'] ?? 'Completed',
      notes: json['notes'],
      warehouseId: json['warehouseId'],
      createdBy: json['createdBy'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  PosBilling copyWith({
    String? id,
    String? saleNumber,
    String? customerId,
    String? customerName,
    List<SaleItem>? items,
    double? subtotal,
    double? taxAmount,
    double? discountAmount,
    double? totalAmount,
    String? paymentMethod,
    String? paymentReference,
    String? status,
    String? notes,
    String? warehouseId,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PosBilling(
      id: id ?? this.id,
      saleNumber: saleNumber ?? this.saleNumber,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      taxAmount: taxAmount ?? this.taxAmount,
      discountAmount: discountAmount ?? this.discountAmount,
      totalAmount: totalAmount ?? this.totalAmount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentReference: paymentReference ?? this.paymentReference,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      warehouseId: warehouseId ?? this.warehouseId,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class SaleItem {
  final String productId;
  final String productName;
  final String productSku;
  final double unitPrice;
  final int quantity;
  final double discount;
  final double total;

  SaleItem({
    required this.productId,
    required this.productName,
    required this.productSku,
    required this.unitPrice,
    required this.quantity,
    this.discount = 0.0,
    required this.total,
  });

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      'productName': productName,
      'productSku': productSku,
      'unitPrice': unitPrice,
      'quantity': quantity,
      'discount': discount,
      'total': total,
    };
  }

  factory SaleItem.fromJson(Map<String, dynamic> json) {
    return SaleItem(
      productId: json['productId'],
      productName: json['productName'],
      productSku: json['productSku'],
      unitPrice: (json['unitPrice'] as num).toDouble(),
      quantity: json['quantity'] as int,
      discount: (json['discount'] as num?)?.toDouble() ?? 0.0,
      total: (json['total'] as num).toDouble(),
    );
  }
}
