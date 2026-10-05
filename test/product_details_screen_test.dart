import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/catalog/catalog_product.dart';
import 'package:campus_kart/features/catalog/data/staff_catalog_repository.dart';
import 'package:campus_kart/features/catalog/product_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ProductRepository extends StaffCatalogRepository {
  _ProductRepository({this.failure});

  final Object? failure;

  @override
  Future<CampusProduct> product(String sessionToken, String productId) async {
    if (failure != null) throw failure!;
    return const CampusProduct(
      id: 'pen-1',
      name: 'Blue Pen',
      categoryName: 'Stationery',
      priceMinor: 1500,
      unit: 'each',
      stockQuantity: 8,
    );
  }
}

Widget _screen(StaffCatalogRepository repository) {
  return MaterialApp(
    home: ProductDetailsScreen(
      productId: 'pen-1',
      repository: repository,
      sessionToken: () async => 'staff-token',
    ),
  );
}

void main() {
  testWidgets('product details renders the live product', (tester) async {
    await tester.pumpWidget(_screen(_ProductRepository()));
    await tester.pumpAndSettle();

    expect(find.text('Blue Pen'), findsOneWidget);
    expect(find.text('Add to basket'), findsOneWidget);
  });

  testWidgets('product details explains offline access and offers retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(_ProductRepository(failure: const SocketException('offline'))),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
      ),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('product details explains service failures', (tester) async {
    await tester.pumpWidget(
      _screen(
        _ProductRepository(
          failure: const CampusApiException('service down', statusCode: 503),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Product details are temporarily unavailable. Retry when the service is ready.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('product details explains an expired session', (tester) async {
    await tester.pumpWidget(
      _screen(
        _ProductRepository(
          failure: const CampusApiException('expired', statusCode: 401),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Your session has expired. Sign in again to view this product.',
      ),
      findsOneWidget,
    );
  });
}
