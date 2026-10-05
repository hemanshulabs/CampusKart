class CampusAuditEvent {
  const CampusAuditEvent({
    required this.id,
    required this.source,
    required this.actorClerkUserId,
    required this.actorDisplayName,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.reason,
    required this.changedFields,
    required this.createdAt,
  });

  final String id;
  final String source;
  final String actorClerkUserId;
  final String? actorDisplayName;
  final String entityType;
  final String entityId;
  final String action;
  final String? reason;
  final Object? changedFields;
  final DateTime createdAt;

  factory CampusAuditEvent.fromJson(Map<String, dynamic> json) =>
      CampusAuditEvent(
        id: json['id'] as String,
        source: json['source'] as String,
        actorClerkUserId: json['actorClerkUserId'] as String,
        actorDisplayName: json['actorDisplayName'] as String?,
        entityType: json['entityType'] as String,
        entityId: json['entityId'] as String,
        action: json['action'] as String,
        reason: json['reason'] as String?,
        changedFields: json['changedFields'],
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      );

  String get actor => actorDisplayName?.trim().isNotEmpty == true
      ? actorDisplayName!
      : actorClerkUserId;
}
