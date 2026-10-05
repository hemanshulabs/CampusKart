class CampusCatalogReviewProduct {
  const CampusCatalogReviewProduct({
    required this.id,
    required this.supplierId,
    required this.categoryId,
    required this.name,
    required this.priceMinor,
    required this.unit,
    required this.stockQuantity,
    required this.status,
    required this.isAvailable,
  });

  final String id;
  final String supplierId;
  final String categoryId;
  final String name;
  final int priceMinor;
  final String unit;
  final int stockQuantity;
  final String status;
  final bool isAvailable;

  factory CampusCatalogReviewProduct.fromJson(Map<String, dynamic> json) {
    return CampusCatalogReviewProduct(
      id: json['id'] as String,
      supplierId: json['supplierId'] as String,
      categoryId: json['categoryId'] as String,
      name: json['name'] as String,
      priceMinor: (json['priceMinor'] as num).toInt(),
      unit: json['unit'] as String,
      stockQuantity: (json['stockQuantity'] as num).toInt(),
      status: json['status'] as String,
      isAvailable: json['isAvailable'] as bool,
    );
  }

  String get formattedPrice => '₹${(priceMinor / 100).toStringAsFixed(2)}';
}
