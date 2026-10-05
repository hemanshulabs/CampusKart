import '../../../core/catalog/catalog_category.dart';

String? catalogCategoryIdForName(
  List<CatalogCategory> categories,
  String name,
) {
  final normalizedName = name.trim().toLowerCase();
  for (final category in categories) {
    if (category.name.toLowerCase() == normalizedName) return category.id;
  }
  return null;
}
