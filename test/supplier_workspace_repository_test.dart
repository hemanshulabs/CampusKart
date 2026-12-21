import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/catalog/campus_supplier_product.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/supplier/data/supplier_workspace_repository.dart';
import 'package:campus_kart/features/supplier/domain/supplier_workflow.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSupplierApiClient extends CampusApiClient {
  String? updatedOrderId;
  String? updatedStatus;
  String? updateReason;
  int productWrites = 0;
  int? productPriceMinor;

  @override
  Future<CampusOrder> updateOrderStatus(
    String sessionToken,
    String orderId,
    String status, {
    String? reason,
    String? supplierId,
    bool collected = false,
  }) async {
    updatedOrderId = orderId;
    updatedStatus = status;
    updateReason = reason;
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

  @override
  Future<CampusSupplierProduct> createSupplierProduct(
    String sessionToken, {
    required String name,
    required String categoryId,
    required int priceMinor,
    required String unit,
    required int stockQuantity,
    String? description,
    String? imageUrl,
  }) async {
    productWrites++;
    productPriceMinor = priceMinor;
    return CampusSupplierProduct(
      id: 'product-1',
      name: name,
      categoryId: categoryId,
      priceMinor: priceMinor,
      unit: unit,
      stockQuantity: stockQuantity,
      status: 'pending_review',
      isAvailable: false,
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
  test('supplier UI offers only assigned fulfillment transitions', () {
    expect(nextSupplierOrderStatus('accepted'), 'preparing');
    expect(nextSupplierOrderStatus('preparing'), 'ready');
    expect(nextSupplierOrderStatus('placed'), 'accepted');
    expect(nextSupplierOrderStatus('ready'), 'completed');
    expect(nextSupplierOrderStatus('cancelled'), isNull);
  });

  test('supplier repository forwards next status with audit reason', () async {
    final api = _FakeSupplierApiClient();

    final updated = await SupplierWorkspaceRepository(
      apiClient: api,
    ).advanceOrder('token', _order('accepted'));

    expect(updated.status, 'preparing');
    expect(api.updatedOrderId, 'order-1');
    expect(api.updatedStatus, 'preparing');
    expect(api.updateReason, 'Supplier fulfillment update');
  });

  test('supplier repository does not call API for invalid transition', () {
    final api = _FakeSupplierApiClient();

    expect(
      () => SupplierWorkspaceRepository(
        apiClient: api,
      ).advanceOrder('token', _order('completed')),
      throwsStateError,
    );

    expect(api.updatedOrderId, isNull);
  });

  test('price parsing is shared by supplier create and edit forms', () {
    expect(parseSupplierPriceMinor('12'), 1200);
    expect(parseSupplierPriceMinor('12.5'), 1250);
    expect(parseSupplierPriceMinor(' 0.05 '), 5);
    expect(parseSupplierPriceMinor('12.345'), isNull);
    expect(parseSupplierPriceMinor('-1'), isNull);
  });

  test('supplier product draft forwards minor-unit price', () async {
    final api = _FakeSupplierApiClient();

    final product = await SupplierWorkspaceRepository(apiClient: api)
        .createProduct(
          'token',
          const SupplierProductDraft(
            name: 'Notebook',
            categoryId: 'stationery',
            priceMinor: 1250,
            unit: 'each',
            stockQuantity: 10,
          ),
        );

    expect(product.status, 'pending_review');
    expect(api.productWrites, 1);
    expect(api.productPriceMinor, 1250);
  });
}
