import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/catalog/catalog_product.dart';
import 'package:campus_kart/features/catalog/data/staff_catalog_repository.dart';
import 'package:campus_kart/features/catalog/product_details_screen.dart';
import 'package:campus_kart/features/catalog/widgets/product_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ProductRepository extends StaffCatalogRepository {
  _ProductRepository({this.failure, this.imageUrl});

  final Object? failure;
  final String? imageUrl;

  @override
  Future<CampusProduct> product(String sessionToken, String productId) async {
    if (failure != null) throw failure!;
    return CampusProduct(
      id: 'pen-1',
      name: 'Blue Pen',
      categoryName: 'Stationery',
      priceMinor: 1500,
      unit: 'each',
      stockQuantity: 8,
      imageUrl: imageUrl,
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

  testWidgets('tapping hero image opens and closes full-screen viewer', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(_ProductRepository(imageUrl: 'https://example.com/blue-pen.png')),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.open_in_full_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.open_in_full_rounded));
    await tester.pumpAndSettle();

    expect(find.byType(ProductImageViewerScreen), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byTooltip('Close full screen image'), findsOneWidget);

    await tester.tap(find.byTooltip('Close full screen image'));
    await tester.pumpAndSettle();

    expect(find.byType(ProductImageViewerScreen), findsNothing);
    expect(find.byType(ProductDetailsScreen), findsOneWidget);
  });

  testWidgets('product without image hides full-screen action', (tester) async {
    await tester.pumpWidget(_screen(_ProductRepository()));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.open_in_full_rounded), findsNothing);
    expect(find.byType(ProductImageViewerScreen), findsNothing);
  });
}
