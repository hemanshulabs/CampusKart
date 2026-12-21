import 'package:campus_kart/core/catalog/catalog_category.dart';
import 'package:campus_kart/core/catalog/catalog_product.dart';
import 'package:campus_kart/features/catalog/data/staff_catalog_repository.dart';
import 'package:campus_kart/features/catalog/product_category_listing_screen.dart';
import 'package:campus_kart/features/catalog/product_search_results_screen.dart';
import 'package:campus_kart/features/catalog/widgets/product_image.dart';
import 'package:campus_kart/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _HomeCatalogRepository extends StaffCatalogRepository {
  String? lastCategoryId;
  String? lastToken;

  @override
  Future<List<CatalogCategory>> categories(String sessionToken) async {
    lastToken = sessionToken;
    return const [CatalogCategory(id: 'stationery-id', name: 'Stationery')];
  }

  @override
  Future<List<CampusProduct>> products(
    String sessionToken, {
    String query = '',
    String? categoryId,
    int limit = 24,
    int offset = 0,
  }) async {
    lastToken = sessionToken;
    lastCategoryId = categoryId;
    return const [
      CampusProduct(
        id: 'pen-1',
        name: 'Blue Pen',
        categoryName: 'Stationery',
        priceMinor: 1500,
        unit: 'each',
        stockQuantity: 8,
      ),
    ];
  }
}

void main() {
  for (final width in [320.0, 768.0]) {
    testWidgets('Shop layout adapts at width $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 860);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(width < 400 ? 1.5 : 1)),
            child: child!,
          ),
          home: HomeScreen(
            catalogRepository: _HomeCatalogRepository(),
            sessionToken: () async => 'staff-token',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Products'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Blue Pen'),
        140,
        scrollable: find.byType(Scrollable).first,
      );
      final grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
      final layout =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(layout.crossAxisCount, width < 400 ? 1 : 4);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('staff home hides back arrow above an existing route', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/home',
        routes: {
          '/': (_) => const Scaffold(body: Text('Previous screen')),
          '/home': (_) => HomeScreen(
            catalogRepository: _HomeCatalogRepository(),
            sessionToken: () async => 'staff-token',
          ),
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(
      Navigator.of(tester.element(find.byType(HomeScreen))).canPop(),
      isTrue,
    );
    expect(find.byType(BackButton), findsNothing);
    await tester.tap(find.text('Search campus products'));
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets(
    'Home uses server categories and opens protected catalog routes',
    (tester) async {
      final repository = _HomeCatalogRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            catalogRepository: repository,
            sessionToken: () async => 'staff-token',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.lastToken, 'staff-token');
      expect(find.text('Stationery'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'Stationery category')),
        findsOneWidget,
      );
      expect(find.byType(SliverGrid), findsOneWidget);
      expect(find.byType(StaffProductGridCard), findsOneWidget);
      expect(find.text('Deals'), findsNothing);
      expect(find.text('Free Delivery'), findsNothing);

      await tester.tap(find.text('Search campus products'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductSearchResultsScreen), findsOneWidget);
      expect(find.text('Blue Pen'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stationery'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductCategoryListingScreen), findsOneWidget);
      expect(repository.lastCategoryId, 'stationery-id');
      expect(find.text('Blue Pen'), findsOneWidget);
    },
  );
}
