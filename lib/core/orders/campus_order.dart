class CampusOrder {
  const CampusOrder({
    required this.id,
    required this.orderReference,
    required this.status,
    required this.pickupLocation,
    required this.pickupWindow,
    required this.totalMinor,
    required this.createdAt,
    this.pickupDate,
    this.items = const [],
    this.portions = const [],
    this.alert,
    this.paymentMethod = 'pay_at_pickup',
    this.paymentStatus = 'pending',
  });

  final String id;
  final String orderReference;
  final String status;
  final String pickupLocation;
  final String pickupWindow;
  // A campus calendar date, independent of the device time zone.
  final String? pickupDate;

  String get pickupSchedule {
    final date = pickupDate;
    if (date == null) return pickupWindow;
    final displayDate = date.split('-').reversed.join('/');
    return '$displayDate • $pickupWindow';
  }

  final int totalMinor;
  final DateTime createdAt;
  final List<CampusOrderItem> items;
  final List<OrderPortion> portions;
  final String? alert;
  final String paymentMethod;
  final String paymentStatus;
  bool get needsCash =>
      paymentMethod == 'pay_at_pickup' && paymentStatus != 'paid';
  bool get canCancel =>
      status == 'placed' &&
      portions.every(
        (p) => const ['placed', 'rejected', 'cancelled'].contains(p.status),
      );

  factory CampusOrder.fromJson(Map<String, dynamic> json) {
    return CampusOrder(
      id: json['id'] as String,
      orderReference: json['orderReference'] as String,
      status: json['status'] as String,
      pickupLocation: json['pickupLocation'] as String,
      pickupDate: json['pickupDate'] as String?,
      pickupWindow: json['pickupWindow'] as String,
      totalMinor: (json['totalMinor'] as num).toInt(),
      createdAt: DateTime.parse(json['createdAt'] as String),
      alert: json['alert'] as String?,
      paymentMethod: json['paymentMethod'] as String? ?? 'pay_at_pickup',
      paymentStatus: json['paymentStatus'] as String? ?? 'pending',
      portions: (json['portions'] as List? ?? const [])
          .map((p) => OrderPortion.fromJson(p as Map<String, dynamic>))
          .toList(),
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((item) => CampusOrderItem.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  String get formattedTotal => '₹${(totalMinor / 100).toStringAsFixed(2)}';
}

class OrderPortion {
  OrderPortion.fromJson(Map<String, dynamic> json)
    : id = json['supplierId'] as String,
      name = json['name'] as String,
      status = json['status'] as String,
      items = json['items'] as String? ?? '',
      reason = json['reason'] as String?,
      actorRole = json['actorRole'] as String?,
      updated = DateTime.parse(json['updatedAt'] as String).toLocal(),
      subtotal = (json['subtotalMinor'] as num).toInt(),
      collected = (json['collectedMinor'] as num?)?.toInt() ?? 0;
  final String id, name, status, items;
  final String? reason, actorRole;
  final DateTime updated;
  final int subtotal, collected;
  String get amount => '\u20b9${(subtotal / 100).toStringAsFixed(2)}';
  bool get excluded => status == 'rejected' || status == 'cancelled';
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
