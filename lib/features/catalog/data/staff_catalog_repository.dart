import '../../../core/auth/campus_api_client.dart';
import '../../../core/catalog/catalog_category.dart';
import '../../../core/catalog/catalog_product.dart';

/// Staff-facing catalog reads. Authentication and publication checks stay on the API.
class StaffCatalogRepository {
  StaffCatalogRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<List<CatalogCategory>> categories(String sessionToken) =>
      _apiClient.getCategories(sessionToken);

  Future<List<CampusProduct>> products(
    String sessionToken, {
    String query = '',
    String? categoryId,
    int limit = 24,
    int offset = 0,
  }) => _apiClient.getProducts(
    sessionToken,
    query: query,
    categoryId: categoryId,
    limit: limit,
    offset: offset,
  );

  Future<CampusProduct> product(String sessionToken, String productId) =>
      _apiClient.getProduct(sessionToken, productId);
}
