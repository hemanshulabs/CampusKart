import 'package:campus_kart/core/admin/campus_audit_event.dart';
import 'package:campus_kart/core/admin/campus_reconciliation_payment.dart';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/catalog/campus_catalog_review_product.dart';
import 'package:campus_kart/features/admin/data/admin_audit_repository.dart';
import 'package:campus_kart/features/admin/data/admin_catalog_repository.dart';
import 'package:campus_kart/features/admin/data/admin_payment_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdminApiClient extends CampusApiClient {
  String? reviewedProductId;
  String? reviewAction;
  String? paymentReason;
  String? paymentReference;
  String? auditSource;
  String? auditQuery;

  @override
  Future<CampusCatalogReviewProduct> reviewCatalogProduct(
    String sessionToken,
    String productId,
    String action,
  ) async {
    reviewedProductId = productId;
    reviewAction = action;
    return CampusCatalogReviewProduct(
      id: productId,
      supplierId: 'supplier-1',
      categoryId: 'category-1',
      name: 'Notebook',
      priceMinor: 100,
      unit: 'each',
      stockQuantity: 5,
      status: 'published',
      isAvailable: true,
    );
  }

  @override
  Future<CampusReconciliationPayment> updateReconciliationPayment(
    String sessionToken,
    String orderId, {
    required String status,
    String? reference,
    required String reason,
  }) async {
    paymentReason = reason;
    paymentReference = reference;
    return CampusReconciliationPayment(
      orderId: orderId,
      orderReference: 'CK-1',
      totalMinor: 100,
      orderStatus: 'completed',
      status: status,
      updatedAt: DateTime.utc(2026, 10, 6),
      reference: reference,
    );
  }

  @override
  Future<List<CampusAuditEvent>> getAuditEvents(
    String sessionToken, {
    String? source,
    String? query,
  }) async {
    auditSource = source;
    auditQuery = query;
    return const [];
  }
}

void main() {
  test('catalog review action forwards through repository', () async {
    final api = _FakeAdminApiClient();

    final product = await AdminCatalogRepository(
      apiClient: api,
    ).reviewProduct('token', 'product-1', 'approve');

    expect(product.status, 'published');
    expect(api.reviewedProductId, 'product-1');
    expect(api.reviewAction, 'approve');
  });

  test('payment update keeps trimmed audit details', () async {
    final api = _FakeAdminApiClient();
    final repository = AdminPaymentRepository(apiClient: api);

    expect(
      () => repository.update('token', 'order-1', status: 'paid', reason: 'no'),
      throwsArgumentError,
    );
    expect(api.paymentReason, isNull);

    await repository.update(
      'token',
      'order-1',
      status: 'paid',
      reference: '  receipt-1  ',
      reason: '  Verified receipt  ',
    );
    expect(api.paymentReference, 'receipt-1');
    expect(api.paymentReason, 'Verified receipt');
  });

  test('audit search forwards source and text filters', () async {
    final api = _FakeAdminApiClient();

    final events = await AdminAuditRepository(
      apiClient: api,
    ).search('token', source: 'catalog', query: 'Notebook');

    expect(events, isEmpty);
    expect(api.auditSource, 'catalog');
    expect(api.auditQuery, 'Notebook');
  });
}
