import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/admin/data/admin_order_repository.dart';
import 'package:campus_kart/features/admin/domain/admin_order_workflow.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdminOrderApiClient extends CampusApiClient {
  String? statusFilter;
  String? supplierFilter;
  String? updatedStatus;
  String? updatedReason;

  @override
  Future<List<CampusOrder>> getOrders(
    String sessionToken, {
    String? status,
    String? supplierId,
    String? from,
    String? to,
    String? issue,
  }) async {
    statusFilter = status;
    supplierFilter = supplierId;
    return const [];
  }

  @override
  Future<CampusOrder> updateOrderStatus(
    String sessionToken,
    String orderId,
    String status, {
    String? reason,
    String? supplierId,
    bool collected = false,
  }) async {
    updatedStatus = status;
    updatedReason = reason;
    return CampusOrder(
      id: orderId,
      orderReference: 'CK-1',
      status: status,
      pickupLocation: 'Campus',
      pickupWindow: '09:00-16:00',
      totalMinor: 100,
      createdAt: DateTime.utc(2026, 10, 6),
    );
  }
}

CampusOrder _order(String status) => CampusOrder(
  id: 'order-1',
  orderReference: 'CK-1',
  status: status,
  pickupLocation: 'Campus',
  pickupWindow: '09:00-16:00',
  totalMinor: 100,
  createdAt: DateTime.utc(2026, 10, 6),
);

void main() {
  test('administrator UI only offers forward fulfillment transitions', () {
    expect(nextAdminOrderStatus('placed'), 'accepted');
    expect(nextAdminOrderStatus('accepted'), 'preparing');
    expect(nextAdminOrderStatus('preparing'), 'ready');
    expect(nextAdminOrderStatus('ready'), 'completed');
    expect(nextAdminOrderStatus('completed'), isNull);
    expect(nextAdminOrderStatus('cancelled'), isNull);
  });

  test('admin repository forwards filters', () async {
    final api = _FakeAdminOrderApiClient();

    await AdminOrderRepository(
      apiClient: api,
    ).list('token', status: 'ready', supplierId: 'supplier-1');

    expect(api.statusFilter, 'ready');
    expect(api.supplierFilter, 'supplier-1');
  });

  test('admin transition requires an audit reason and forwards it', () async {
    final api = _FakeAdminOrderApiClient();
    final repository = AdminOrderRepository(apiClient: api);

    expect(
      () => repository.advance('token', _order('accepted'), reason: 'no'),
      throwsArgumentError,
    );
    expect(api.updatedStatus, isNull);

    final updated = await repository.advance(
      'token',
      _order('accepted'),
      reason: '  Supplier confirmed stock  ',
    );
    expect(updated.status, 'preparing');
    expect(api.updatedReason, 'Supplier confirmed stock');
  });

  test('terminal order is not advanced', () {
    final api = _FakeAdminOrderApiClient();

    expect(
      () => AdminOrderRepository(
        apiClient: api,
      ).advance('token', _order('completed'), reason: 'No transition'),
      throwsStateError,
    );
    expect(api.updatedStatus, isNull);
  });
}
