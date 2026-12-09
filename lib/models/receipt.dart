class Receipt {
  final String id;
  final String receiptNumber; // Auto-generated
  final String saleId; // Reference to POS Billing or Sales Invoice
  final String? saleNumber;
  final String? customerId;
  final String? customerName;
  final double amount;
  final String paymentMethod; // Cash, Card, Mobile Payment, Bank Transfer, etc.
  final String? paymentReference;
  final String? bankName;
  final String? checkNumber;
  final DateTime paymentDate;
  final String status; // Completed, Pending, Failed
  final String? notes;
  final String createdBy; // User ID
  final DateTime createdAt;
  final DateTime? updatedAt;

  Receipt({
    required this.id,
    required this.receiptNumber,
    required this.saleId,
    this.saleNumber,
    this.customerId,
    this.customerName,
    required this.amount,
    required this.paymentMethod,
    this.paymentReference,
    this.bankName,
    this.checkNumber,
    required this.paymentDate,
    this.status = 'Completed',
    this.notes,
    required this.createdBy,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'receiptNumber': receiptNumber,
      'saleId': saleId,
      'saleNumber': saleNumber,
      'customerId': customerId,
      'customerName': customerName,
      'amount': amount,
      'paymentMethod': paymentMethod,
      'paymentReference': paymentReference,
      'bankName': bankName,
      'checkNumber': checkNumber,
      'paymentDate': paymentDate.toIso8601String(),
      'status': status,
      'notes': notes,
      'createdBy': createdBy,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory Receipt.fromJson(Map<String, dynamic> json) {
    return Receipt(
      id: json['id'],
      receiptNumber: json['receiptNumber'],
      saleId: json['saleId'],
      saleNumber: json['saleNumber'],
      customerId: json['customerId'],
      customerName: json['customerName'],
      amount: (json['amount'] as num).toDouble(),
      paymentMethod: json['paymentMethod'],
      paymentReference: json['paymentReference'],
      bankName: json['bankName'],
      checkNumber: json['checkNumber'],
      paymentDate: DateTime.parse(json['paymentDate']),
      status: json['status'] ?? 'Completed',
      notes: json['notes'],
      createdBy: json['createdBy'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  Receipt copyWith({
    String? id,
    String? receiptNumber,
    String? saleId,
    String? saleNumber,
    String? customerId,
    String? customerName,
    double? amount,
    String? paymentMethod,
    String? paymentReference,
    String? bankName,
    String? checkNumber,
    DateTime? paymentDate,
    String? status,
    String? notes,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Receipt(
      id: id ?? this.id,
      receiptNumber: receiptNumber ?? this.receiptNumber,
      saleId: saleId ?? this.saleId,
      saleNumber: saleNumber ?? this.saleNumber,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      amount: amount ?? this.amount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentReference: paymentReference ?? this.paymentReference,
      bankName: bankName ?? this.bankName,
      checkNumber: checkNumber ?? this.checkNumber,
      paymentDate: paymentDate ?? this.paymentDate,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
