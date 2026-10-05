enum CampusPaymentStatus { unpaid, pending, paid, refunded, failed }

class CampusPayment {
  const CampusPayment({required this.status, this.reference, this.updatedAt});

  final CampusPaymentStatus status;
  final String? reference;
  final DateTime? updatedAt;

  factory CampusPayment.fromJson(Map<String, dynamic> json) {
    final status = switch (json['status']) {
      'unpaid' => CampusPaymentStatus.unpaid,
      'pending' => CampusPaymentStatus.pending,
      'paid' => CampusPaymentStatus.paid,
      'refunded' => CampusPaymentStatus.refunded,
      'failed' => CampusPaymentStatus.failed,
      _ => throw const FormatException('Unknown CampusKart payment status'),
    };
    return CampusPayment(
      status: status,
      reference: json['reference'] as String?,
      updatedAt: json['updatedAt'] == null
          ? null
          : DateTime.parse(json['updatedAt'] as String),
    );
  }
}
