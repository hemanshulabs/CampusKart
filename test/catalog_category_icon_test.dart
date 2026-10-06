import 'package:campus_kart/core/catalog/catalog_category_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'starter categories use meaningful icons and unknown names have a fallback',
    () {
      expect(catalogCategoryIcon('Vegetables'), Icons.eco_outlined);
      expect(catalogCategoryIcon('Fruits'), Icons.local_florist_outlined);
      expect(catalogCategoryIcon('Groceries'), Icons.shopping_bag_outlined);
      expect(catalogCategoryIcon('Beverages'), Icons.local_cafe_outlined);
      expect(catalogCategoryIcon('Stationery'), Icons.menu_book_outlined);
      expect(
        catalogCategoryIcon('Office Supplies'),
        Icons.business_center_outlined,
      );
      expect(catalogCategoryIcon('Campus essentials'), Icons.category_outlined);
    },
  );

  testWidgets('category icon view exposes an accessible category label', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: catalogCategoryIconView('Stationery'))),
    );
    expect(find.bySemanticsLabel('Stationery category'), findsOneWidget);
  });
}
