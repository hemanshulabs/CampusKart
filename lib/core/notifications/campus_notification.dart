class CampusNotification {
  const CampusNotification({
    required this.id,
    required this.orderId,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String orderId;
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;

  factory CampusNotification.fromJson(Map<String, dynamic> json) {
    return CampusNotification(
      id: json['id'] as String,
      orderId: json['orderId'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      isRead: json['isRead'] as bool,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
