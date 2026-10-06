import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/catalog/campus_supplier_product.dart';
import 'package:campus_kart/features/supplier/data/supplier_workspace_repository.dart';
import 'package:campus_kart/features/supplier/supplier_product_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends SupplierWorkspaceRepository {
  Object? failure;
  List<CampusSupplierProduct> items = const [
    CampusSupplierProduct(
      id: 'pen',
      name: 'Blue Pen',
      categoryId: 'stationery',
      priceMinor: 1500,
      unit: 'each',
      stockQuantity: 8,
      status: 'published',
      isAvailable: true,
    ),
    CampusSupplierProduct(
      id: 'notebook',
      name: 'Notebook',
      categoryId: 'stationery',
      priceMinor: 3000,
      unit: 'each',
      stockQuantity: 5,
      status: 'draft',
      isAvailable: false,
    ),
  ];

  @override
  Future<List<CampusSupplierProduct>> products(String token) async {
    expect(token, 'supplier-token');
    if (failure != null) throw failure!;
    return items;
  }
}

Widget _screen(_Repository repository) => MaterialApp(
  home: SupplierProductListScreen(
    repository: repository,
    sessionToken: () async => 'supplier-token',
  ),
);

void main() {
  testWidgets('retry preserves supplier search and status filter', (
    tester,
  ) async {
    final repository = _Repository();
    await tester.pumpWidget(_screen(repository));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Published'));
    await tester.enterText(find.byType(TextField), 'pen');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    repository.failure = const SocketException('offline');
    await tester.tap(find.byTooltip('Refresh products'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FloatingActionButton>(find.byType(FloatingActionButton))
          .onPressed,
      isNull,
    );

    repository.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'pen',
    );
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Published'))
          .selected,
      isTrue,
    );
    expect(find.text('Blue Pen'), findsOneWidget);
    expect(find.text('Notebook'), findsNothing);
  });

  testWidgets('unmatched search has a specific empty message', (tester) async {
    await tester.pumpWidget(_screen(_Repository()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'unknown product');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('No products match your search'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('No products match your search'), findsOneWidget);
    expect(find.text('No products yet'), findsNothing);
  });

  testWidgets('empty catalog remains distinct from search results', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(_Repository()..items = []));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('No products yet'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('No products yet'), findsOneWidget);
  });

  for (final entry in {
    401: 'Your session has expired. Sign in again to view your products.',
    403:
        'Supplier catalog access is unavailable. Contact the CampusKart administrator.',
    503:
        'Your products are temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('supplier catalog explains status ${entry.key}', (
      tester,
    ) async {
      final repository = _Repository()
        ..failure = CampusApiException('failed', statusCode: entry.key);
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Blue Pen'), findsNothing);
    });
  }
}
