import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/catalog/catalog_category.dart';
import 'package:campus_kart/core/catalog/catalog_product.dart';
import 'package:campus_kart/features/catalog/data/staff_catalog_repository.dart';
import 'package:campus_kart/features/catalog/domain/catalog_sort.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCatalogApiClient extends CampusApiClient {
  String? seenToken;
  String? seenQuery;
  String? seenCategoryId;
  int? seenLimit;
  int? seenOffset;

  @override
  Future<List<CatalogCategory>> getCategories(String sessionToken) async {
    seenToken = sessionToken;
    return const [CatalogCategory(id: 'stationery', name: 'Stationery')];
  }

  @override
  Future<List<CampusProduct>> getProducts(
    String sessionToken, {
    String query = '',
    String? categoryId,
    int limit = 24,
    int offset = 0,
  }) async {
    seenToken = sessionToken;
    seenQuery = query;
    seenCategoryId = categoryId;
    seenLimit = limit;
    seenOffset = offset;
    return const [];
  }
}

void main() {
  test('catalog repository forwards scoped search and pagination', () async {
    final api = _FakeCatalogApiClient();
    final repository = StaffCatalogRepository(apiClient: api);

    final categories = await repository.categories('staff-token');
    final products = await repository.products(
      'staff-token',
      query: 'pen',
      categoryId: 'stationery',
      limit: 12,
      offset: 24,
    );

    expect(categories.single.name, 'Stationery');
    expect(products, isEmpty);
    expect(api.seenToken, 'staff-token');
    expect(api.seenQuery, 'pen');
    expect(api.seenCategoryId, 'stationery');
    expect(api.seenLimit, 12);
    expect(api.seenOffset, 24);
  });

  test(
    'catalog sorting preserves the server page and sorts by selected rule',
    () {
      const products = [
        CampusProduct(
          id: 'a',
          name: 'Zinc',
          categoryName: 'Office',
          priceMinor: 100,
          unit: 'each',
          stockQuantity: 0,
        ),
        CampusProduct(
          id: 'b',
          name: 'apple',
          categoryName: 'Food',
          priceMinor: 300,
          unit: 'each',
          stockQuantity: 5,
        ),
      ];

      expect(sortCatalogProducts(products, CatalogSort.name).map((p) => p.id), [
        'b',
        'a',
      ]);
      expect(
        sortCatalogProducts(products, CatalogSort.price).map((p) => p.id),
        ['a', 'b'],
      );
      expect(
        sortCatalogProducts(
          products,
          CatalogSort.availability,
        ).map((p) => p.id),
        ['b', 'a'],
      );
      expect(products.map((p) => p.id), ['a', 'b']);
    },
  );
}
