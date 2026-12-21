class CampusReconciliationPayment {
  const CampusReconciliationPayment({
    required this.orderId,
    required this.orderReference,
    required this.totalMinor,
    required this.orderStatus,
    required this.status,
    required this.updatedAt,
    this.reference,
    this.method = 'pay_at_pickup',
  });
  final String orderId;
  final String orderReference;
  final int totalMinor;
  final String orderStatus;
  final String status;
  final DateTime updatedAt;
  final String? reference;
  final String method;
  factory CampusReconciliationPayment.fromJson(Map<String, dynamic> json) =>
      CampusReconciliationPayment(
        orderId: json['orderId'] as String,
        orderReference: json['orderReference'] as String,
        totalMinor: (json['totalMinor'] as num).toInt(),
        orderStatus: json['orderStatus'] as String,
        status: json['status'] as String,
        reference: json['reference'] as String?,
        method: json['method'] as String? ?? 'pay_at_pickup',
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
  String get formattedTotal => '₹${(totalMinor / 100).toStringAsFixed(2)}';
}
