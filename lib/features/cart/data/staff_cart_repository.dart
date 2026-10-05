import '../../../core/auth/campus_api_client.dart';
import '../../../core/cart/campus_cart.dart';

/// Staff cart operations. The server validates ownership, stock, and prices.
class StaffCartRepository {
  StaffCartRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<CampusCart> get(String sessionToken) =>
      _apiClient.getCart(sessionToken);

  Future<CampusCart> setQuantity(
    String sessionToken,
    String productId,
    int quantity,
  ) => _apiClient.updateCartItem(sessionToken, productId, quantity);

  Future<CampusCart> remove(String sessionToken, String productId) =>
      _apiClient.removeCartItem(sessionToken, productId);

  Future<CampusCart> clear(String sessionToken) =>
      _apiClient.clearCart(sessionToken);

  /// The cart API accepts an absolute quantity. Add to the existing quantity
  /// rather than replacing it when a product is selected more than once.
  Future<CampusCart> addProduct(
    String sessionToken,
    String productId,
    int quantity,
  ) async {
    if (quantity < 1) {
      throw ArgumentError.value(quantity, 'quantity', 'Must be positive');
    }
    final cart = await get(sessionToken);
    final existing = cart.items
        .where((item) => item.productId == productId)
        .map((item) => item.quantity)
        .firstOrNull;
    return setQuantity(sessionToken, productId, (existing ?? 0) + quantity);
  }
}
