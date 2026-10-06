import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/catalog/catalog_category.dart';
import 'package:campus_kart/core/catalog/campus_supplier_product.dart';
import 'package:campus_kart/features/supplier/data/supplier_workspace_repository.dart';
import 'package:campus_kart/features/supplier/domain/supplier_workflow.dart';
import 'package:campus_kart/features/supplier/supplier_edit_product_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _product = CampusSupplierProduct.fromJson({
  'id': 'pen',
  'name': 'Blue Pen',
  'categoryId': 'stationery',
  'priceMinor': 1500,
  'unit': 'piece',
  'stockQuantity': 8,
  'status': 'published',
  'isAvailable': true,
  'description': 'Blue ink pen',
  'imageUrl': 'https://example.test/pen.png',
});

class _Repository extends SupplierWorkspaceRepository {
  Object? loadFailure;
  List<CatalogCategory> categoryItems = const [
    CatalogCategory(id: 'stationery', name: 'Stationery'),
  ];
  SupplierProductDraft? submitted;

  @override
  Future<List<CatalogCategory>> categories(String token) async {
    expect(token, 'supplier-token');
    if (loadFailure != null) throw loadFailure!;
    return categoryItems;
  }

  @override
  Future<CampusSupplierProduct> updateProduct(
    String token,
    String productId,
    SupplierProductDraft draft,
  ) async {
    expect(token, 'supplier-token');
    expect(productId, 'pen');
    submitted = draft;
    throw const SocketException('offline');
  }
}

Widget _screen(_Repository repository) => MaterialApp(
  home: SupplierEditProductScreen(
    product: _product,
    repository: repository,
    sessionToken: () async => 'supplier-token',
  ),
);

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

void main() {
  testWidgets(
    'category retry restores form with existing description and image',
    (tester) async {
      final repository = _Repository()
        ..loadFailure = const SocketException('offline');
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
        ),
        findsOneWidget,
      );
      repository.loadFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Stationery'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      await tester.scrollUntilVisible(
        _field('Description'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester.widget<TextField>(_field('Description')).controller!.text,
        'Blue ink pen',
      );
      await tester.scrollUntilVisible(
        _field('Approved image URL'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester.widget<TextField>(_field('Approved image URL')).controller!.text,
        'https://example.test/pen.png',
      );
    },
  );

  testWidgets(
    'failed save retains edited name and forwards existing optional fields',
    (tester) async {
      final repository = _Repository();
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Product name'), 'Updated Blue Pen');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Save changes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(repository.submitted!.name, 'Updated Blue Pen');
      expect(repository.submitted!.description, 'Blue ink pen');
      expect(repository.submitted!.imageUrl, 'https://example.test/pen.png');
      expect(
        find.text(
          'Unable to confirm product changes. Your edits are kept. Check your catalog before saving again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Product updated and sent for review.'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save changes'),
            )
            .onPressed,
        isNotNull,
      );
      await tester.scrollUntilVisible(
        _field('Product name'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester.widget<TextField>(_field('Product name')).controller!.text,
        'Updated Blue Pen',
      );
    },
  );

  testWidgets('empty categories explain recovery without exposing save', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(_Repository()..categoryItems = []));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'No product categories are available. Ask the CampusKart administrator to add a category, then retry.',
      ),
      findsOneWidget,
    );
    expect(find.text('Save changes'), findsNothing);
  });

  for (final entry in {
    401: 'Your session has expired. Sign in again to edit this product.',
    403:
        'Supplier catalog access is unavailable. Contact the CampusKart administrator.',
    503:
        'Product categories are temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('edit categories explain status ${entry.key}', (tester) async {
      final repository = _Repository()
        ..loadFailure = CampusApiException('failed', statusCode: entry.key);
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
    });
  }
}
