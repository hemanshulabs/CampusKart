import '../../../core/auth/campus_api_client.dart';
import '../../../core/orders/campus_order.dart';
import '../domain/reorder_result.dart';

/// Staff order data operations. The API enforces account ownership and roles.
class StaffOrderRepository {
  StaffOrderRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<List<CampusOrder>> list(String sessionToken) =>
      _apiClient.getOrders(sessionToken);

  Future<CampusOrder> get(String sessionToken, String orderId) =>
      _apiClient.getOrder(sessionToken, orderId);

  Future<CampusOrder> place(String sessionToken, String idempotencyKey) =>
      _apiClient.placeOrder(sessionToken, idempotencyKey);

  Future<CampusOrder> cancel(String sessionToken, String orderId) =>
      _apiClient.updateOrderStatus(
        sessionToken,
        orderId,
        'cancelled',
        reason: 'Cancelled by staff',
      );

  Future<ReorderResult> addPreviousItemsToCart(
    String sessionToken,
    CampusOrder order,
  ) async {
    final cart = await _apiClient.getCart(sessionToken);
    final quantities = {
      for (final item in cart.items) item.productId: item.quantity,
    };
    final unavailable = <String>[];
    var addedCount = 0;

    for (final item in order.items) {
      final nextQuantity = (quantities[item.productId] ?? 0) + item.quantity;
      try {
        await _apiClient.updateCartItem(
          sessionToken,
          item.productId,
          nextQuantity,
        );
        quantities[item.productId] = nextQuantity;
        addedCount++;
      } on CampusApiException catch (error) {
        // A stale/unavailable product may be skipped; account or server failures
        // must remain visible instead of being reported as missing products.
        if (![400, 404, 409, 422].contains(error.statusCode)) rethrow;
        unavailable.add(item.productName);
      }
    }

    return ReorderResult(
      addedCount: addedCount,
      unavailableNames: List.unmodifiable(unavailable),
    );
  }
}
