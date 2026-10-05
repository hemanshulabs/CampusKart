import '../../../core/admin/campus_admin_catalog.dart';
import '../../../core/auth/campus_api_client.dart';
import '../../../core/catalog/campus_catalog_review_product.dart';

/// Administrator catalog reads and mutations; server authorization is decisive.
class AdminCatalogRepository {
  AdminCatalogRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<List<CampusCatalogReviewProduct>> reviewQueue(String token) =>
      _apiClient.getCatalogReviewProducts(token);

  Future<CampusCatalogReviewProduct> reviewProduct(
    String token,
    String productId,
    String action,
  ) => _apiClient.reviewCatalogProduct(token, productId, action);

  Future<List<CampusAdminCatalogProduct>> products(
    String token, {
    String? status,
    String? query,
  }) => _apiClient.getAdminCatalogProducts(token, status: status, query: query);

  Future<List<CampusCatalogHistoryEvent>> productHistory(
    String token,
    String productId,
  ) => _apiClient.getCatalogProductHistory(token, productId);

  Future<List<CampusAdminCategory>> categories(String token) =>
      _apiClient.getAdminCategories(token);

  Future<CampusAdminCategory> createCategory(
    String token, {
    required String name,
    required String reason,
  }) => _apiClient.createAdminCategory(token, name: name, reason: reason);

  Future<CampusAdminCategory> setCategoryStatus(
    String token,
    String categoryId, {
    required bool isActive,
    required String reason,
  }) => _apiClient.updateAdminCategoryStatus(
    token,
    categoryId,
    isActive: isActive,
    reason: reason,
  );
}
