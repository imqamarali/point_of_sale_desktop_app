class CustomerLedgerEntry {
  final String id;
  final String customerId;
  final DateTime date;
  final String type; // 'Sale', 'Payment', 'Return', 'Adjustment'
  final double debit;
  final double credit;
  final double balance;
  final String? reference; // Reference to sale, payment, etc.
  final String? description;
  final DateTime createdAt;

  CustomerLedgerEntry({
    required this.id,
    required this.customerId,
    required this.date,
    required this.type,
    this.debit = 0.0,
    this.credit = 0.0,
    this.balance = 0.0,
    this.reference,
    this.description,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customerId': customerId,
      'date': date.toIso8601String(),
      'type': type,
      'debit': debit,
      'credit': credit,
      'balance': balance,
      'reference': reference,
      'description': description,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CustomerLedgerEntry.fromJson(Map<String, dynamic> json) {
    return CustomerLedgerEntry(
      id: json['id'] as String,
      customerId: json['customerId'] as String,
      date: DateTime.parse(json['date'] as String),
      type: json['type'] as String,
      debit: (json['debit'] as num?)?.toDouble() ?? 0.0,
      credit: (json['credit'] as num?)?.toDouble() ?? 0.0,
      balance: (json['balance'] as num?)?.toDouble() ?? 0.0,
      reference: json['reference'] as String?,
      description: json['description'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  CustomerLedgerEntry copyWith({
    String? id,
    String? customerId,
    DateTime? date,
    String? type,
    double? debit,
    double? credit,
    double? balance,
    String? reference,
    String? description,
    DateTime? createdAt,
  }) {
    return CustomerLedgerEntry(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      date: date ?? this.date,
      type: type ?? this.type,
      debit: debit ?? this.debit,
      credit: credit ?? this.credit,
      balance: balance ?? this.balance,
      reference: reference ?? this.reference,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
