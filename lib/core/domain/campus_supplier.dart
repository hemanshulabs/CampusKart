class CampusSupplier {
  const CampusSupplier({
    required this.id,
    required this.name,
    required this.status,
    this.contactName,
  });

  final String id;
  final String name;
  final String status;
  final String? contactName;

  factory CampusSupplier.fromJson(Map<String, dynamic> json) {
    return CampusSupplier(
      id: json['id'] as String,
      name: json['name'] as String,
      status: json['status'] as String,
      contactName: json['contactName'] as String?,
    );
  }
}
