class CampusProduct {
  const CampusProduct({
    required this.id,
    required this.name,
    required this.categoryName,
    required this.priceMinor,
    required this.unit,
    required this.stockQuantity,
    this.description,
    this.imageUrl,
  });

  final String id;
  final String name;
  final String categoryName;
  final int priceMinor;
  final String unit;
  final int stockQuantity;
  final String? description;
  final String? imageUrl;

  factory CampusProduct.fromJson(Map<String, dynamic> json) {
    return CampusProduct(
      id: json['id'] as String,
      name: json['name'] as String,
      categoryName: json['categoryName'] as String,
      priceMinor: (json['priceMinor'] as num).toInt(),
      unit: json['unit'] as String,
      stockQuantity: (json['stockQuantity'] as num).toInt(),
      description: json['description'] as String?,
      imageUrl: json['imageUrl'] as String?,
    );
  }

  String get formattedPrice => '₹${(priceMinor / 100).toStringAsFixed(2)}';
}
