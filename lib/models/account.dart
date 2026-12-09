enum AccountType { asset, liability, equity, income, expense }

class Account {
  final String id;
  final String accountNumber; // e.g., '1000', '2000'
  final String name;
  final AccountType type;
  final String groupId; // Reference to AccountGroup
  final String categoryId; // Reference to AccountCategory
  final String? parentId; // For sub-accounts
  final String? description;
  final double openingBalance;
  final double currentBalance;
  final String? bankAccountNumber;
  final String? bankName;
  final bool isSystemAccount; // System accounts cannot be deleted
  final bool isActive;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Account({
    required this.id,
    required this.accountNumber,
    required this.name,
    required this.type,
    required this.groupId,
    required this.categoryId,
    this.parentId,
    this.description,
    this.openingBalance = 0.0,
    this.currentBalance = 0.0,
    this.bankAccountNumber,
    this.bankName,
    this.isSystemAccount = false,
    this.isActive = true,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'accountNumber': accountNumber,
      'name': name,
      'type': type.toString().split('.').last,
      'groupId': groupId,
      'categoryId': categoryId,
      'parentId': parentId,
      'description': description,
      'openingBalance': openingBalance,
      'currentBalance': currentBalance,
      'bankAccountNumber': bankAccountNumber,
      'bankName': bankName,
      'isSystemAccount': isSystemAccount,
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory Account.fromJson(Map<String, dynamic> json) {
    return Account(
      id: json['id'],
      accountNumber: json['accountNumber'],
      name: json['name'],
      type: AccountType.values.firstWhere(
        (e) => e.toString().split('.').last == json['type'],
        orElse: () => AccountType.asset,
      ),
      groupId: json['groupId'],
      categoryId: json['categoryId'],
      parentId: json['parentId'],
      description: json['description'],
      openingBalance: (json['openingBalance'] as num?)?.toDouble() ?? 0.0,
      currentBalance: (json['currentBalance'] as num?)?.toDouble() ?? 0.0,
      bankAccountNumber: json['bankAccountNumber'],
      bankName: json['bankName'],
      isSystemAccount: json['isSystemAccount'] ?? false,
      isActive: json['isActive'] ?? true,
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  Account copyWith({
    String? id,
    String? accountNumber,
    String? name,
    AccountType? type,
    String? groupId,
    String? categoryId,
    String? parentId,
    String? description,
    double? openingBalance,
    double? currentBalance,
    String? bankAccountNumber,
    String? bankName,
    bool? isSystemAccount,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Account(
      id: id ?? this.id,
      accountNumber: accountNumber ?? this.accountNumber,
      name: name ?? this.name,
      type: type ?? this.type,
      groupId: groupId ?? this.groupId,
      categoryId: categoryId ?? this.categoryId,
      parentId: parentId ?? this.parentId,
      description: description ?? this.description,
      openingBalance: openingBalance ?? this.openingBalance,
      currentBalance: currentBalance ?? this.currentBalance,
      bankAccountNumber: bankAccountNumber ?? this.bankAccountNumber,
      bankName: bankName ?? this.bankName,
      isSystemAccount: isSystemAccount ?? this.isSystemAccount,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
