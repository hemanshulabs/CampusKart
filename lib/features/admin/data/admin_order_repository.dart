import '../../../core/auth/campus_api_client.dart';
import '../../../core/domain/campus_order_status_event.dart';
import '../../../core/orders/campus_order.dart';
import '../domain/admin_order_workflow.dart';

/// Administrator order reads and audited transitions.
class AdminOrderRepository {
  AdminOrderRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<List<CampusOrder>> list(
    String sessionToken, {
    String? status,
    String? supplierId,
    String? from,
    String? to,
    String? issue,
  }) => _apiClient.getOrders(
    sessionToken,
    status: status,
    supplierId: supplierId,
    from: from,
    to: to,
    issue: issue,
  );

  Future<List<CampusOrderStatusEvent>> history(
    String sessionToken,
    String orderId,
  ) => _apiClient.getOrderHistory(sessionToken, orderId);

  Future<CampusOrder> overridePortion(
    String token,
    CampusOrder order,
    OrderPortion part,
    String next,
    String reason,
  ) => _apiClient.updateOrderStatus(
    token,
    order.id,
    next,
    supplierId: part.id,
    reason: reason.trim(),
    collected: next == 'completed' && order.needsCash,
  );

  Future<CampusOrder> advance(
    String sessionToken,
    CampusOrder order, {
    required String reason,
  }) {
    final next = nextAdminOrderStatus(order.status);
    if (next == null) {
      throw StateError('This order has no next fulfillment state.');
    }
    if (reason.trim().length < 3) {
      throw ArgumentError.value(reason, 'reason', 'Audit reason is required');
    }
    return _apiClient.updateOrderStatus(
      sessionToken,
      order.id,
      next,
      reason: reason.trim(),
    );
  }
}
