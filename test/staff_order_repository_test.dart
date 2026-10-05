import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/cart/campus_cart.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/orders/data/staff_order_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeOrderApiClient extends CampusApiClient {
  final quantities = <String, int>{};
  final rejectedProducts = <String, int>{};

  @override
  Future<CampusCart> getCart(String sessionToken) async =>
      const CampusCart(items: [], subtotalMinor: 0);

  @override
  Future<CampusCart> updateCartItem(
    String sessionToken,
    String productId,
    int quantity,
  ) async {
    final status = rejectedProducts[productId];
    if (status != null) {
      throw CampusApiException('Update failed', statusCode: status);
    }
    quantities[productId] = quantity;
    return const CampusCart(items: [], subtotalMinor: 0);
  }
}

void main() {
  final order = CampusOrder(
    id: 'order-1',
    orderReference: 'CK-1',
    status: 'completed',
    pickupLocation: 'Campus',
    pickupWindow: '09:00-16:00',
    totalMinor: 1000,
    createdAt: DateTime.utc(2026, 10, 5),
    items: const [
      CampusOrderItem(
        productId: 'available',
        productName: 'Notebook',
        unitPriceMinor: 500,
        unit: 'each',
        quantity: 2,
      ),
      CampusOrderItem(
        productId: 'unavailable',
        productName: 'Pen',
        unitPriceMinor: 100,
        unit: 'each',
        quantity: 1,
      ),
    ],
  );

  test('reorder adds available items and reports stale products', () async {
    final api = _FakeOrderApiClient()..rejectedProducts['unavailable'] = 409;

    final result = await StaffOrderRepository(
      apiClient: api,
    ).addPreviousItemsToCart('token', order);

    expect(result.addedCount, 1);
    expect(result.unavailableNames, ['Pen']);
    expect(api.quantities, {'available': 2});
  });

  test('reorder propagates authentication failures', () async {
    final api = _FakeOrderApiClient()..rejectedProducts['available'] = 401;

    await expectLater(
      StaffOrderRepository(
        apiClient: api,
      ).addPreviousItemsToCart('token', order),
      throwsA(
        isA<CampusApiException>().having(
          (error) => error.statusCode,
          'statusCode',
          401,
        ),
      ),
    );
  });
}
