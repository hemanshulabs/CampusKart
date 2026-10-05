import '../../../core/auth/campus_account.dart';
import '../../../core/auth/campus_api_client.dart';
import '../../../core/catalog/catalog_category.dart';
import '../../../core/catalog/campus_supplier_product.dart';
import '../../../core/orders/campus_order.dart';
import '../domain/supplier_workflow.dart';

/// Supplier data operations. The API owns role, organization, and item checks.
class SupplierWorkspaceRepository {
  SupplierWorkspaceRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<CampusAccount> account(String sessionToken) =>
      _apiClient.getCurrentAccount(sessionToken);

  Future<List<CampusOrder>> assignedOrders(String sessionToken) =>
      _apiClient.getOrders(sessionToken);

  Future<CampusOrder> assignedOrder(String sessionToken, String orderId) =>
      _apiClient.getOrder(sessionToken, orderId);

  Future<CampusOrder> advanceOrder(String sessionToken, CampusOrder order) {
    final next = nextSupplierOrderStatus(order.status);
    if (next == null) {
      throw StateError('This order cannot be advanced by a supplier.');
    }
    return _apiClient.updateOrderStatus(
      sessionToken,
      order.id,
      next,
      reason: 'Supplier fulfillment update',
    );
  }

  Future<List<CatalogCategory>> categories(String sessionToken) =>
      _apiClient.getCategories(sessionToken);

  Future<List<CampusSupplierProduct>> products(String sessionToken) =>
      _apiClient.getSupplierProducts(sessionToken);

  Future<CampusSupplierProduct> createProduct(
    String sessionToken,
    SupplierProductDraft draft,
  ) => _apiClient.createSupplierProduct(
    sessionToken,
    name: draft.name,
    categoryId: draft.categoryId,
    priceMinor: draft.priceMinor,
    unit: draft.unit,
    stockQuantity: draft.stockQuantity,
    description: draft.description,
    imageUrl: draft.imageUrl,
  );

  Future<CampusSupplierProduct> updateProduct(
    String sessionToken,
    String productId,
    SupplierProductDraft draft,
  ) => _apiClient.updateSupplierProduct(
    sessionToken,
    productId,
    name: draft.name,
    categoryId: draft.categoryId,
    priceMinor: draft.priceMinor,
    unit: draft.unit,
    stockQuantity: draft.stockQuantity,
    description: draft.description,
    imageUrl: draft.imageUrl,
  );
}
