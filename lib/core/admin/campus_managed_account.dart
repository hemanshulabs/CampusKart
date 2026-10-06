class CampusManagedAccount {
  const CampusManagedAccount({
    required this.clerkUserId,
    required this.role,
    required this.status,
    required this.updatedAt,
    this.displayName,
    this.contactEmail,
    this.supplierId,
  });

  final String clerkUserId;
  final String role;
  final String status;
  final DateTime updatedAt;
  final String? displayName;
  final String? contactEmail;
  final String? supplierId;

  factory CampusManagedAccount.fromJson(Map<String, dynamic> json) {
    return CampusManagedAccount(
      clerkUserId: json['clerkUserId'] as String,
      role: json['role'] as String,
      status: json['status'] as String,
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      displayName: json['displayName'] as String?,
      contactEmail: json['contactEmail'] as String?,
      supplierId: json['supplierId'] as String?,
    );
  }

  String get label =>
      displayName?.trim().isNotEmpty == true ? displayName! : clerkUserId;
}
