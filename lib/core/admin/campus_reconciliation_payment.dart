class CampusReconciliationPayment {
  const CampusReconciliationPayment({
    required this.orderId,
    required this.orderReference,
    required this.totalMinor,
    required this.orderStatus,
    required this.status,
    required this.updatedAt,
    this.reference,
  });
  final String orderId;
  final String orderReference;
  final int totalMinor;
  final String orderStatus;
  final String status;
  final DateTime updatedAt;
  final String? reference;
  factory CampusReconciliationPayment.fromJson(Map<String, dynamic> json) =>
      CampusReconciliationPayment(
        orderId: json['orderId'] as String,
        orderReference: json['orderReference'] as String,
        totalMinor: (json['totalMinor'] as num).toInt(),
        orderStatus: json['orderStatus'] as String,
        status: json['status'] as String,
        reference: json['reference'] as String?,
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
  String get formattedTotal => '₹${(totalMinor / 100).toStringAsFixed(2)}';
}
