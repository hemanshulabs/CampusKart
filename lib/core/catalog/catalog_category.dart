class CatalogCategory {
  const CatalogCategory({required this.id, required this.name});

  final String id;
  final String name;

  factory CatalogCategory.fromJson(Map<String, dynamic> json) {
    return CatalogCategory(
      id: json['id'] as String,
      name: json['name'] as String,
    );
  }
}
