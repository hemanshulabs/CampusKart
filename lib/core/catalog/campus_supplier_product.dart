class CampusSupplierProduct {
  const CampusSupplierProduct({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.priceMinor,
    required this.unit,
    required this.stockQuantity,
    required this.status,
    required this.isAvailable,
    this.imageUrl,
    this.description,
  });

  final String id;
  final String name;
  final String categoryId;
  final int priceMinor;
  final String unit;
  final int stockQuantity;
  final String status;
  final bool isAvailable;
  final String? imageUrl;
  final String? description;

  factory CampusSupplierProduct.fromJson(Map<String, dynamic> json) {
    return CampusSupplierProduct(
      id: json['id'] as String,
      name: json['name'] as String,
      categoryId: json['categoryId'] as String,
      priceMinor: (json['priceMinor'] as num).toInt(),
      unit: json['unit'] as String,
      stockQuantity: (json['stockQuantity'] as num).toInt(),
      status: json['status'] as String,
      isAvailable: json['isAvailable'] as bool,
      imageUrl: json['imageUrl'] as String?,
      description: json['description'] as String?,
    );
  }

  String get formattedPrice => '₹${(priceMinor / 100).toStringAsFixed(2)}';
}
