import '../../../core/catalog/catalog_product.dart';

enum CatalogSort { name, price, availability }

/// Sorts a copy so presentation state and pagination order are not mutated.
List<CampusProduct> sortCatalogProducts(
  Iterable<CampusProduct> products,
  CatalogSort sort,
) {
  final sorted = products.toList();
  sorted.sort(
    (a, b) => switch (sort) {
      CatalogSort.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      CatalogSort.price => a.priceMinor.compareTo(b.priceMinor),
      CatalogSort.availability => b.stockQuantity.compareTo(a.stockQuantity),
    },
  );
  return sorted;
}
