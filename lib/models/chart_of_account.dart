// Chart of Accounts is essentially a hierarchical view of all accounts
// This model represents a node in the COA tree structure
class ChartOfAccountNode {
  final String id;
  final String accountId; // Reference to Account
  final String? parentNodeId; // For hierarchical structure
  final int level; // Depth in the tree (0 = root)
  final int displayOrder;
  final bool isExpanded; // For UI purposes
  final DateTime createdAt;
  final DateTime? updatedAt;

  ChartOfAccountNode({
    required this.id,
    required this.accountId,
    this.parentNodeId,
    this.level = 0,
    this.displayOrder = 0,
    this.isExpanded = false,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'accountId': accountId,
      'parentNodeId': parentNodeId,
      'level': level,
      'displayOrder': displayOrder,
      'isExpanded': isExpanded,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory ChartOfAccountNode.fromJson(Map<String, dynamic> json) {
    return ChartOfAccountNode(
      id: json['id'],
      accountId: json['accountId'],
      parentNodeId: json['parentNodeId'],
      level: json['level'] ?? 0,
      displayOrder: json['displayOrder'] ?? 0,
      isExpanded: json['isExpanded'] ?? false,
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  ChartOfAccountNode copyWith({
    String? id,
    String? accountId,
    String? parentNodeId,
    int? level,
    int? displayOrder,
    bool? isExpanded,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChartOfAccountNode(
      id: id ?? this.id,
      accountId: accountId ?? this.accountId,
      parentNodeId: parentNodeId ?? this.parentNodeId,
      level: level ?? this.level,
      displayOrder: displayOrder ?? this.displayOrder,
      isExpanded: isExpanded ?? this.isExpanded,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
