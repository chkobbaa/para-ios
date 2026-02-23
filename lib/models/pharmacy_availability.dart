class PharmacyAvailability {
  final String? productId;
  final String? pharmacyId;
  final String productName;
  final String pharmacyName;
  final bool inStock;
  final double? price;
  final DateTime lastUpdated;
  final int stockQuantity;

  const PharmacyAvailability({
    this.productId,
    this.pharmacyId,
    required this.productName,
    required this.pharmacyName,
    required this.inStock,
    required this.price,
    required this.lastUpdated,
    this.stockQuantity = 0,
  });

  PharmacyAvailability copyWith({
    bool? inStock,
    double? price,
    DateTime? lastUpdated,
    int? stockQuantity,
  }) {
    return PharmacyAvailability(
      productId: productId,
      pharmacyId: pharmacyId,
      productName: productName,
      pharmacyName: pharmacyName,
      inStock: inStock ?? this.inStock,
      price: price ?? this.price,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      stockQuantity: stockQuantity ?? this.stockQuantity,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      'pharmacyId': pharmacyId,
      'productName': productName,
      'pharmacyName': pharmacyName,
      'inStock': inStock,
      'price': price,
      'lastUpdated': lastUpdated.toIso8601String(),
      'stockQuantity': stockQuantity,
    };
  }

  factory PharmacyAvailability.fromJson(Map<String, dynamic> json) {
    return PharmacyAvailability(
      productId: json['productId'] as String?,
      pharmacyId: json['pharmacyId'] as String?,
      productName: json['productName'] as String,
      pharmacyName: json['pharmacyName'] as String,
      inStock: json['inStock'] as bool,
      price: (json['price'] as num?)?.toDouble(),
      lastUpdated: DateTime.parse(json['lastUpdated'] as String),
      stockQuantity: (json['stockQuantity'] as int?) ?? 0,
    );
  }

  factory PharmacyAvailability.fromSupabase(Map<String, dynamic> json) {
    final product = json['products'] as Map<String, dynamic>?;
    final pharmacy = json['pharmacies'] as Map<String, dynamic>?;

    return PharmacyAvailability(
      productId: json['product_id'] as String?,
      pharmacyId: json['pharmacy_id'] as String?,
      productName: product?['produit'] as String? ?? '',
      pharmacyName: pharmacy?['name'] as String? ?? '',
      inStock: (json['in_stock'] as bool?) ?? false,
      price: (json['price'] as num?)?.toDouble(),
      lastUpdated: DateTime.parse(json['last_updated'] as String),
      stockQuantity: (json['stock_quantity'] as int?) ?? 0,
    );
  }
}
