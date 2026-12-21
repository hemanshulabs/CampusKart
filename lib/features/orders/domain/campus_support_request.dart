class CampusSupportRequest {
  const CampusSupportRequest({
    required this.reference,
    required this.orderId,
    required this.orderReference,
    required this.issueType,
    required this.message,
    required this.status,
    required this.createdAt,
    this.resolution,
    this.resolvedAt,
  });

  final String reference;
  final String orderId;
  final String orderReference;
  final String issueType;
  final String message;
  final String status;
  final DateTime createdAt;
  final String? resolution;
  final DateTime? resolvedAt;

  factory CampusSupportRequest.fromJson(Map<String, dynamic> json) =>
      CampusSupportRequest(
        reference: json['reference'] as String,
        orderId: json['orderId'] as String,
        orderReference: json['orderReference'] as String,
        issueType: json['issueType'] as String,
        message: json['message'] as String,
        status: json['status'] as String,
        resolution: json['resolution'] as String?,
        resolvedAt: DateTime.tryParse(json['resolvedAt'] as String? ?? ''),
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
