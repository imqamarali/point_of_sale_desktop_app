class AccountingTransaction {
  final String id; // transaction_id
  final String type; // Receiving, Payment, Journal, Adjustment
  final String voucherNo;
  final String? referenceNo; // e.g. invoice number / sale number
  final String? referenceType; // SalesInvoice / PosBilling / etc.
  final String? referenceId;
  final double amount;
  final DateTime voucherDate;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String debitAccountId;
  final String creditAccountId;
  final String? narration;
  final String approvalStatus; // Pending, Approved, Rejected, Completed

  AccountingTransaction({
    required this.id,
    required this.type,
    required this.voucherNo,
    this.referenceNo,
    this.referenceType,
    this.referenceId,
    required this.amount,
    required this.voucherDate,
    required this.createdAt,
    this.updatedAt,
    required this.debitAccountId,
    required this.creditAccountId,
    this.narration,
    this.approvalStatus = 'Pending',
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'voucherNo': voucherNo,
      'referenceNo': referenceNo,
      'referenceType': referenceType,
      'referenceId': referenceId,
      'amount': amount,
      'voucherDate': voucherDate.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'debitAccountId': debitAccountId,
      'creditAccountId': creditAccountId,
      'narration': narration,
      'approvalStatus': approvalStatus,
    };
  }

  factory AccountingTransaction.fromJson(Map<String, dynamic> json) {
    return AccountingTransaction(
      id: json['id'],
      type: json['type'],
      voucherNo: json['voucherNo'],
      referenceNo: json['referenceNo'],
      referenceType: json['referenceType'],
      referenceId: json['referenceId'],
      amount: (json['amount'] as num).toDouble(),
      voucherDate: DateTime.parse(json['voucherDate']),
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
      debitAccountId: json['debitAccountId'],
      creditAccountId: json['creditAccountId'],
      narration: json['narration'],
      approvalStatus: json['approvalStatus'] ?? 'Pending',
    );
  }

  AccountingTransaction copyWith({
    String? id,
    String? type,
    String? voucherNo,
    String? referenceNo,
    String? referenceType,
    String? referenceId,
    double? amount,
    DateTime? voucherDate,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? debitAccountId,
    String? creditAccountId,
    String? narration,
    String? approvalStatus,
  }) {
    return AccountingTransaction(
      id: id ?? this.id,
      type: type ?? this.type,
      voucherNo: voucherNo ?? this.voucherNo,
      referenceNo: referenceNo ?? this.referenceNo,
      referenceType: referenceType ?? this.referenceType,
      referenceId: referenceId ?? this.referenceId,
      amount: amount ?? this.amount,
      voucherDate: voucherDate ?? this.voucherDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      debitAccountId: debitAccountId ?? this.debitAccountId,
      creditAccountId: creditAccountId ?? this.creditAccountId,
      narration: narration ?? this.narration,
      approvalStatus: approvalStatus ?? this.approvalStatus,
    );
  }
}
