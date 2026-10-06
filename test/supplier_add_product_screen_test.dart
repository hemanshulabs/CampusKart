import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/catalog/catalog_category.dart';
import 'package:campus_kart/core/catalog/campus_supplier_product.dart';
import 'package:campus_kart/features/supplier/data/supplier_workspace_repository.dart';
import 'package:campus_kart/features/supplier/domain/supplier_workflow.dart';
import 'package:campus_kart/features/supplier/supplier_add_product_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
  Future<CampusSupplierProduct> createProduct(
    String token,
    SupplierProductDraft draft,
  ) async {
    expect(token, 'supplier-token');
    submitted = draft;
    throw const SocketException('offline');
  }
}

Widget _screen(_Repository repository) => MaterialApp(
  home: SupplierAddProductScreen(
    repository: repository,
    sessionToken: () async => 'supplier-token',
  ),
);

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

Future<void> _showSubmit(WidgetTester tester) async {
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('Submit for review'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
}

void main() {
  testWidgets(
    'category retry clears the error and preserves typed product name',
    (tester) async {
      final repository = _Repository()
        ..loadFailure = const SocketException('offline');
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Product name'), 'Blue Pen');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      repository.loadFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Stationery'), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Product name')).controller!.text,
        'Blue Pen',
      );
      expect(find.text('Retry'), findsNothing);
      await _showSubmit(tester);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Submit for review'),
            )
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('empty categories block submission and explain recovery', (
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
    await _showSubmit(tester);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Submit for review'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('failed creation retains the draft and does not report success', (
    tester,
  ) async {
    final repository = _Repository();
    await tester.pumpWidget(_screen(repository));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Product name'), 'Blue Pen');
    final price = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.hintText == '0.00',
    );
    await tester.scrollUntilVisible(
      price,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(price, '15.50');
    await tester.scrollUntilVisible(
      _field('Opening stock'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(_field('Opening stock'), '8');
    await _showSubmit(tester);
    await tester.tap(find.text('Submit for review'));
    await tester.pumpAndSettle();
    expect(repository.submitted!.name, 'Blue Pen');
    expect(repository.submitted!.priceMinor, 1550);
    expect(repository.submitted!.stockQuantity, 8);
    expect(
      find.text(
        'Unable to confirm product submission. Your form is kept. Check your catalog before submitting again.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Product submitted for administrator review.'),
      findsNothing,
    );
    await tester.scrollUntilVisible(
      _field('Product name'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.widget<TextField>(_field('Product name')).controller!.text,
      'Blue Pen',
    );
  });

  for (final entry in {
    401: 'Your session has expired. Sign in again to load product categories.',
    403:
        'Supplier catalog access is unavailable. Contact the CampusKart administrator.',
    503:
        'Product categories are temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('category loading explains status ${entry.key}', (
      tester,
    ) async {
      final repository = _Repository()
        ..loadFailure = CampusApiException('failed', statusCode: entry.key);
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
    });
  }
}
