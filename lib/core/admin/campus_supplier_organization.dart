class CampusSupplierOrganization {
  const CampusSupplierOrganization({
    required this.id,
    required this.name,
    required this.status,
    required this.memberCount,
    required this.updatedAt,
    this.contactName,
    this.contactEmail,
  });

  final String id;
  final String name;
  final String status;
  final int memberCount;
  final DateTime updatedAt;
  final String? contactName;
  final String? contactEmail;

  factory CampusSupplierOrganization.fromJson(Map<String, dynamic> json) {
    return CampusSupplierOrganization(
      id: json['id'] as String,
      name: json['name'] as String,
      status: json['status'] as String,
      memberCount: (json['memberCount'] as num).toInt(),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      contactName: json['contactName'] as String?,
      contactEmail: json['contactEmail'] as String?,
    );
  }
}
