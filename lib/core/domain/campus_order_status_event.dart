class CampusOrderStatusEvent {
  const CampusOrderStatusEvent({
    required this.id,
    required this.orderId,
    required this.toStatus,
    required this.createdAt,
    this.fromStatus,
    this.reason,
  });

  final String id;
  final String orderId;
  final String? fromStatus;
  final String toStatus;
  final String? reason;
  final DateTime createdAt;

  factory CampusOrderStatusEvent.fromJson(Map<String, dynamic> json) {
    return CampusOrderStatusEvent(
      id: json['id'] as String,
      orderId: json['orderId'] as String,
      fromStatus: json['fromStatus'] as String?,
      toStatus: json['toStatus'] as String,
      reason: json['reason'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
