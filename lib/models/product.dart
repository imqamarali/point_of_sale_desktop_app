class Product {
  final String id;
  final String name;
  final String sku;
  final String? barcode;
  final String? categoryId;
  final String? description;
  final double price;
  final double costPrice;
  final int stock;
  final int minStock;
  final String unit; // e.g., 'pcs', 'kg', 'liters'
  final String? warehouseId;
  final bool isActive;
  final String? imageUrl;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Product({
    required this.id,
    required this.name,
    required this.sku,
    this.barcode,
    this.categoryId,
    this.description,
    required this.price,
    required this.costPrice,
    this.stock = 0,
    this.minStock = 0,
    this.unit = 'pcs',
    this.warehouseId,
    this.isActive = true,
    this.imageUrl,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'sku': sku,
      'barcode': barcode,
      'categoryId': categoryId,
      'description': description,
      'price': price,
      'costPrice': costPrice,
      'stock': stock,
      'minStock': minStock,
      'unit': unit,
      'warehouseId': warehouseId,
      'isActive': isActive,
      'imageUrl': imageUrl,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'],
      name: json['name'],
      sku: json['sku'],
      barcode: json['barcode'],
      categoryId: json['categoryId'],
      description: json['description'],
      price: (json['price'] ?? 0.0).toDouble(),
      costPrice: (json['costPrice'] ?? 0.0).toDouble(),
      stock: json['stock'] ?? 0,
      minStock: json['minStock'] ?? 0,
      unit: json['unit'] ?? 'pcs',
      warehouseId: json['warehouseId'],
      isActive: json['isActive'] ?? true,
      imageUrl: json['imageUrl'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt:
          json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    );
  }

  Product copyWith({
    String? id,
    String? name,
    String? sku,
    String? barcode,
    String? categoryId,
    String? description,
    double? price,
    double? costPrice,
    int? stock,
    int? minStock,
    String? unit,
    String? warehouseId,
    bool? isActive,
    String? imageUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      categoryId: categoryId ?? this.categoryId,
      description: description ?? this.description,
      price: price ?? this.price,
      costPrice: costPrice ?? this.costPrice,
      stock: stock ?? this.stock,
      minStock: minStock ?? this.minStock,
      unit: unit ?? this.unit,
      warehouseId: warehouseId ?? this.warehouseId,
      isActive: isActive ?? this.isActive,
      imageUrl: imageUrl ?? this.imageUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
