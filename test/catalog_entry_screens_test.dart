import 'package:campus_kart/core/catalog/catalog_category.dart';
import 'package:campus_kart/core/catalog/catalog_product.dart';
import 'package:campus_kart/features/catalog/data/staff_catalog_repository.dart';
import 'package:campus_kart/features/catalog/discovery_screen.dart';
import 'package:campus_kart/features/catalog/domain/catalog_category_selection.dart';
import 'package:campus_kart/features/catalog/product_category_listing_screen.dart';
import 'package:campus_kart/features/catalog/product_search_results_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

class _CatalogRepository extends StaffCatalogRepository {
  String? seenToken;
  String? seenQuery;
  String? seenCategoryId;

  @override
  Future<List<CatalogCategory>> categories(String sessionToken) async {
    seenToken = sessionToken;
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
    seenToken = sessionToken;
    seenQuery = query;
    seenCategoryId = categoryId;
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

class _OfflineCatalogRepository extends StaffCatalogRepository {
  @override
  Future<List<CatalogCategory>> categories(String sessionToken) async {
    throw const SocketException('offline');
  }
}

void main() {
  test('category entry resolves only a real server category', () {
    const categories = [
      CatalogCategory(id: 'stationery-id', name: 'Stationery'),
    ];
    expect(
      catalogCategoryIdForName(categories, ' stationery '),
      'stationery-id',
    );
    expect(catalogCategoryIdForName(categories, 'Meals'), isNull);
  });

  testWidgets('search results hand the query to the live catalog', (
    tester,
  ) async {
    final repository = _CatalogRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: ProductSearchResultsScreen(
          query: '  pens  ',
          repository: repository,
          sessionToken: () async => 'staff-token',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final discovery = tester.widget<DiscoveryScreen>(
      find.byType(DiscoveryScreen),
    );
    expect(discovery.initialQuery, '  pens  ');
    expect(find.text('pens'), findsOneWidget);
    expect(find.text('Blue Pen'), findsOneWidget);
    expect(repository.seenToken, 'staff-token');
    expect(repository.seenQuery, 'pens');
    expect(repository.seenCategoryId, isNull);
    expect(find.text('Example Product'), findsNothing);
  });

  testWidgets('category listing hands the category to the live catalog', (
    tester,
  ) async {
    final repository = _CatalogRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: ProductCategoryListingScreen(
          categoryName: 'Stationery',
          repository: repository,
          sessionToken: () async => 'staff-token',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final discovery = tester.widget<DiscoveryScreen>(
      find.byType(DiscoveryScreen),
    );
    expect(discovery.initialCategoryName, 'Stationery');
    expect(find.text('Stationery'), findsWidgets);
    expect(find.text('Blue Pen'), findsOneWidget);
    expect(repository.seenToken, 'staff-token');
    expect(repository.seenCategoryId, 'stationery-id');
    expect(find.text('Category Item'), findsNothing);
  });

  testWidgets('catalog explains offline access and offers retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProductSearchResultsScreen(
          query: 'pens',
          repository: _OfflineCatalogRepository(),
          sessionToken: () async => 'staff-token',
        ),
      ),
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
}
