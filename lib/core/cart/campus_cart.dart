class CampusCart {
  const CampusCart({required this.items, required this.subtotalMinor});

  final List<CampusCartItem> items;
  final int subtotalMinor;

  factory CampusCart.fromJson(Map<String, dynamic> json) {
    return CampusCart(
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((item) => CampusCartItem.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      subtotalMinor: (json['subtotalMinor'] as num? ?? 0).toInt(),
    );
  }
}

class CampusCartItem {
  const CampusCartItem({
    required this.productId,
    required this.name,
    required this.categoryName,
    required this.priceMinor,
    required this.unit,
    required this.stockQuantity,
    required this.quantity,
    required this.available,
    this.imageUrl,
  });

  final String productId;
  final String name;
  final String categoryName;
  final int priceMinor;
  final String unit;
  final int stockQuantity;
  final int quantity;
  final bool available;
  final String? imageUrl;

  factory CampusCartItem.fromJson(Map<String, dynamic> json) {
    return CampusCartItem(
      productId: json['productId'] as String,
      name: json['name'] as String,
      categoryName: json['categoryName'] as String,
      priceMinor: (json['priceMinor'] as num).toInt(),
      unit: json['unit'] as String,
      stockQuantity: (json['stockQuantity'] as num).toInt(),
      quantity: (json['quantity'] as num).toInt(),
      available: json['available'] as bool,
      imageUrl: json['imageUrl'] as String?,
    );
  }

  String get formattedPrice => '₹${(priceMinor / 100).toStringAsFixed(2)}';
  String get formattedLineTotal =>
      '₹${(priceMinor * quantity / 100).toStringAsFixed(2)}';
}
