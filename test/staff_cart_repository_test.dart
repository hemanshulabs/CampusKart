import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/cart/campus_cart.dart';
import 'package:campus_kart/features/cart/data/staff_cart_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCartApiClient extends CampusApiClient {
  _FakeCartApiClient(this.items);

  final List<CampusCartItem> items;
  int reads = 0;
  String? updatedProductId;
  int? updatedQuantity;

  @override
  Future<CampusCart> getCart(String sessionToken) async {
    reads++;
    return CampusCart(items: items, subtotalMinor: 0);
  }

  @override
  Future<CampusCart> updateCartItem(
    String sessionToken,
    String productId,
    int quantity,
  ) async {
    updatedProductId = productId;
    updatedQuantity = quantity;
    return CampusCart(items: items, subtotalMinor: 0);
  }
}

void main() {
  test('adding a product increases its existing cart quantity', () async {
    final api = _FakeCartApiClient(const [
      CampusCartItem(
        productId: 'pen',
        name: 'Pen',
        categoryName: 'Stationery',
        priceMinor: 100,
        unit: 'each',
        stockQuantity: 10,
        quantity: 2,
        available: true,
      ),
    ]);

    await StaffCartRepository(apiClient: api).addProduct('token', 'pen', 3);

    expect(api.reads, 1);
    expect(api.updatedProductId, 'pen');
    expect(api.updatedQuantity, 5);
  });

  test('adding a new product uses requested quantity', () async {
    final api = _FakeCartApiClient(const []);

    await StaffCartRepository(apiClient: api).addProduct('token', 'book', 2);

    expect(api.updatedQuantity, 2);
  });

  test('invalid add quantity does not call the API', () async {
    final api = _FakeCartApiClient(const []);

    await expectLater(
      StaffCartRepository(apiClient: api).addProduct('token', 'pen', 0),
      throwsArgumentError,
    );

    expect(api.reads, 0);
    expect(api.updatedQuantity, isNull);
  });
}
