class CampusOrder {
  const CampusOrder({
    required this.id,
    required this.orderReference,
    required this.status,
    required this.pickupLocation,
    required this.pickupWindow,
    required this.totalMinor,
    required this.createdAt,
    this.items = const [],
  });

  final String id;
  final String orderReference;
  final String status;
  final String pickupLocation;
  final String pickupWindow;
  final int totalMinor;
  final DateTime createdAt;
  final List<CampusOrderItem> items;

  factory CampusOrder.fromJson(Map<String, dynamic> json) {
    return CampusOrder(
      id: json['id'] as String,
      orderReference: json['orderReference'] as String,
      status: json['status'] as String,
      pickupLocation: json['pickupLocation'] as String,
      pickupWindow: json['pickupWindow'] as String,
      totalMinor: (json['totalMinor'] as num).toInt(),
      createdAt: DateTime.parse(json['createdAt'] as String),
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((item) => CampusOrderItem.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  String get formattedTotal => '₹${(totalMinor / 100).toStringAsFixed(2)}';
}

class CampusOrderItem {
  const CampusOrderItem({
    required this.productId,
    required this.productName,
    required this.unitPriceMinor,
    required this.unit,
    required this.quantity,
  });

  final String productId;
  final String productName;
  final int unitPriceMinor;
  final String unit;
  final int quantity;

  factory CampusOrderItem.fromJson(Map<String, dynamic> json) {
    return CampusOrderItem(
      productId: json['productId'] as String,
      productName: json['productName'] as String,
      unitPriceMinor: (json['unitPriceMinor'] as num).toInt(),
      unit: json['unit'] as String,
      quantity: (json['quantity'] as num).toInt(),
    );
  }

  String get formattedLineTotal =>
      '₹${(unitPriceMinor * quantity / 100).toStringAsFixed(2)}';
}
