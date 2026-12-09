class PaymentEntry {
  final String id; // payment_id
  final String transactionId;
  final String? referenceNo;
  final String? referenceType;
  final String? referenceId;
  final String accountId;
  final String accountNumber;
  final double debitAmount;
  final double creditAmount;
  final String paymentFor; // Debit or Credit (or any description)
  final DateTime voucherDate;
  final String? narration;
  final String approvalStatus;
  final DateTime createdAt;
  final DateTime? updatedAt;

  PaymentEntry({
    required this.id,
    required this.transactionId,
    this.referenceNo,
    this.referenceType,
    this.referenceId,
    required this.accountId,
    required this.accountNumber,
    required this.debitAmount,
    required this.creditAmount,
    required this.paymentFor,
    required this.voucherDate,
    this.narration,
    this.approvalStatus = 'Pending',
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'transactionId': transactionId,
      'referenceNo': referenceNo,
      'referenceType': referenceType,
      'referenceId': referenceId,
      'accountId': accountId,
      'accountNumber': accountNumber,
      'debitAmount': debitAmount,
      'creditAmount': creditAmount,
      'paymentFor': paymentFor,
      'voucherDate': voucherDate.toIso8601String(),
      'narration': narration,
      'approvalStatus': approvalStatus,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory PaymentEntry.fromJson(Map<String, dynamic> json) {
    return PaymentEntry(
      id: json['id'],
      transactionId: json['transactionId'],
      referenceNo: json['referenceNo'],
      referenceType: json['referenceType'],
      referenceId: json['referenceId'],
      accountId: json['accountId'],
      accountNumber: json['accountNumber'],
      debitAmount: (json['debitAmount'] as num).toDouble(),
      creditAmount: (json['creditAmount'] as num).toDouble(),
      paymentFor: json['paymentFor'],
      voucherDate: DateTime.parse(json['voucherDate']),
      narration: json['narration'],
      approvalStatus: json['approvalStatus'] ?? 'Pending',
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  PaymentEntry copyWith({
    String? id,
    String? transactionId,
    String? referenceNo,
    String? referenceType,
    String? referenceId,
    String? accountId,
    String? accountNumber,
    double? debitAmount,
    double? creditAmount,
    String? paymentFor,
    DateTime? voucherDate,
    String? narration,
    String? approvalStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PaymentEntry(
      id: id ?? this.id,
      transactionId: transactionId ?? this.transactionId,
      referenceNo: referenceNo ?? this.referenceNo,
      referenceType: referenceType ?? this.referenceType,
      referenceId: referenceId ?? this.referenceId,
      accountId: accountId ?? this.accountId,
      accountNumber: accountNumber ?? this.accountNumber,
      debitAmount: debitAmount ?? this.debitAmount,
      creditAmount: creditAmount ?? this.creditAmount,
      paymentFor: paymentFor ?? this.paymentFor,
      voucherDate: voucherDate ?? this.voucherDate,
      narration: narration ?? this.narration,
      approvalStatus: approvalStatus ?? this.approvalStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
