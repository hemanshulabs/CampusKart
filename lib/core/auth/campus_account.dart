enum CampusRole { staff, supplier, administrator }

class CampusAccount {
  const CampusAccount({
    required this.clerkUserId,
    required this.role,
    required this.status,
    this.displayName,
    this.supplierId,
  });

  final String clerkUserId;
  final CampusRole role;
  final String status;
  final String? displayName;
  final String? supplierId;

  factory CampusAccount.fromJson(Map<String, dynamic> json) {
    final role = switch (json['role']) {
      'staff' => CampusRole.staff,
      'supplier' => CampusRole.supplier,
      'administrator' => CampusRole.administrator,
      _ => throw const FormatException('Unknown CampusKart role'),
    };

    return CampusAccount(
      clerkUserId: json['clerkUserId'] as String,
      role: role,
      status: json['status'] as String,
      displayName: json['displayName'] as String?,
      supplierId: json['supplierId'] as String?,
    );
  }
}
