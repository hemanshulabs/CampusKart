class CampusInventory {
  const CampusInventory({
    required this.productId,
    required this.stockQuantity,
    required this.isAvailable,
    this.updatedAt,
  });

  final String productId;
  final int stockQuantity;
  final bool isAvailable;
  final DateTime? updatedAt;

  factory CampusInventory.fromJson(Map<String, dynamic> json) {
    return CampusInventory(
      productId: json['productId'] as String,
      stockQuantity: (json['stockQuantity'] as num).toInt(),
      isAvailable: json['isAvailable'] as bool,
      updatedAt: json['updatedAt'] == null
          ? null
          : DateTime.parse(json['updatedAt'] as String),
    );
  }
}
