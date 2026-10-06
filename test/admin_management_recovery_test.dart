import 'dart:async';
import 'dart:io';
import 'package:campus_kart/core/admin/campus_admin_catalog.dart';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/catalog/campus_catalog_review_product.dart';
import 'package:campus_kart/core/domain/campus_order_status_event.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/admin/admin_order_management_screen.dart';
import 'package:campus_kart/features/admin/admin_product_management_screen.dart';
import 'package:campus_kart/features/admin/data/admin_catalog_repository.dart';
import 'package:campus_kart/features/admin/data/admin_order_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _offline = SocketException('offline');
const _category = CampusAdminCategory(
  id: 'category',
  name: 'Stationery',
  sortOrder: 0,
  isActive: true,
);
CampusOrder _order(String status) => CampusOrder(
  id: 'order',
  orderReference: 'CK-demo',
  status: status,
  pickupLocation: 'Counter',
  pickupWindow: 'Today',
  totalMinor: 1000,
  createdAt: DateTime(2026),
);
CampusCatalogReviewProduct _reviewed() => const CampusCatalogReviewProduct(
  id: 'product',
  supplierId: 'supplier',
  categoryId: 'category',
  name: 'Demo Pen',
  priceMinor: 1000,
  unit: 'piece',
  stockQuantity: 5,
  status: 'paused',
  isAvailable: false,
);

class _Catalog extends AdminCatalogRepository {
  Object? failure,
      reviewFailure,
      categoryFailure,
      addFailure,
      toggleFailure,
      historyFailure;
  String? filter, query;
  int reviews = 0, adds = 0, toggles = 0;
  Completer<CampusCatalogReviewProduct>? pending;
  Completer<CampusAdminCategory>? pendingCategory;
  @override
  Future<List<CampusAdminCatalogProduct>> products(
    String token, {
    String? status,
    String? query,
  }) async {
    expect(token, 'token');
    filter = status;
    this.query = query;
    if (failure != null) throw failure!;
    return [
      CampusAdminCatalogProduct(
        id: 'product',
        name: 'Demo Pen',
        categoryName: 'Stationery',
        supplierId: 'supplier',
        priceMinor: 1000,
        unit: 'piece',
        stockQuantity: 5,
        status: 'published',
        isAvailable: true,
        updatedAt: DateTime(2026),
      ),
    ];
  }

  @override
  Future<CampusCatalogReviewProduct> reviewProduct(
    String token,
    String id,
    String action,
  ) async {
    expect(token, 'token');
    expect(id, 'product');
    expect(action, 'pause');
    reviews++;
    if (reviewFailure != null) throw reviewFailure!;
    return pending != null ? await pending!.future : _reviewed();
  }

  @override
  Future<List<CampusCatalogHistoryEvent>> productHistory(
    String token,
    String id,
  ) async {
    if (historyFailure != null) throw historyFailure!;
    return [];
  }

  @override
  Future<List<CampusAdminCategory>> categories(String token) async {
    if (categoryFailure != null) throw categoryFailure!;
    return [_category];
  }

  @override
  Future<CampusAdminCategory> createCategory(
    String token, {
    required String name,
    required String reason,
  }) async {
    expect(token, 'token');
    expect(name, 'Groceries');
    expect(reason, 'Verified');
    adds++;
    if (addFailure != null) throw addFailure!;
    return pendingCategory != null
        ? await pendingCategory!.future
        : const CampusAdminCategory(
            id: 'new',
            name: 'Groceries',
            sortOrder: 1,
            isActive: true,
          );
  }

  @override
  Future<CampusAdminCategory> setCategoryStatus(
    String token,
    String id, {
    required bool isActive,
    required String reason,
  }) async {
    expect(isActive, isFalse);
    expect(reason, 'Verified');
    toggles++;
    if (toggleFailure != null) throw toggleFailure!;
    return const CampusAdminCategory(
      id: 'category',
      name: 'Stationery',
      sortOrder: 0,
      isActive: false,
    );
  }
}

class _Orders extends AdminOrderRepository {
  Object? failure, updateFailure, historyFailure;
  String? filter, supplier, issue;
  int updates = 0;
  Completer<CampusOrder>? pending;
  @override
  Future<List<CampusOrder>> list(
    String token, {
    String? status,
    String? supplierId,
    String? from,
    String? to,
    String? issue,
  }) async {
    expect(token, 'token');
    filter = status;
    supplier = supplierId;
    this.issue = issue;
    if (failure != null) throw failure!;
    return [_order('placed')];
  }

  @override
  Future<CampusOrder> advance(
    String token,
    CampusOrder order, {
    required String reason,
  }) async {
    expect(token, 'token');
    expect(reason, 'Verified');
    updates++;
    if (updateFailure != null) throw updateFailure!;
    return pending != null ? await pending!.future : _order('accepted');
  }

  @override
  Future<List<CampusOrderStatusEvent>> history(String token, String id) async {
    if (historyFailure != null) throw historyFailure!;
    return [];
  }
}

Widget _products(_Catalog repo) => AdminProductManagementScreen(
  repository: repo,
  sessionToken: () async => 'token',
);
Widget _orders(_Orders repo) => AdminOrderManagementScreen(
  repository: repo,
  sessionToken: () async => 'token',
);
Future<void> _mount(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _dialogButton(String label) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.widgetWithText(FilledButton, label),
);
Future<void> _reason(WidgetTester tester) => tester.enterText(
  find.widgetWithText(TextField, 'Audit reason'),
  'Verified',
);
Future<void> _pause(WidgetTester tester, {bool settle = true}) async {
  await _tap(tester, find.text('Pause'));
  await tester.tap(_dialogButton('Pause'));
  if (settle) await tester.pumpAndSettle();
}

void main() {
  testWidgets('catalog Retry preserves query and publication filter', (
    tester,
  ) async {
    final repo = _Catalog();
    await _mount(tester, _products(repo));
    await tester.enterText(find.byType(TextField), 'Demo');
    repo.failure = _offline;
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Published'));
    expect(find.textContaining('You appear to be offline'), findsOneWidget);
    repo.failure = null;
    await _tap(tester, find.text('Retry'));
    expect(repo.filter, 'published');
    expect(repo.query, 'Demo');
    expect(find.text('Demo Pen'), findsOneWidget);
  });
  testWidgets('failed pause keeps confirmed product and retry updates filter', (
    tester,
  ) async {
    final repo = _Catalog()..reviewFailure = _offline;
    await _mount(tester, _products(repo));
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Published'));
    await _pause(tester);
    expect(find.text('Demo Pen'), findsOneWidget);
    expect(tester.takeException(), isNull);
    repo.reviewFailure = null;
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await _pause(tester);
    expect(repo.reviews, 2);
    expect(find.text('Demo Pen'), findsNothing);
    expect(find.text('Product paused.'), findsOneWidget);
  });
  testWidgets('pending product change disables refresh and all actions', (
    tester,
  ) async {
    final pending = Completer<CampusCatalogReviewProduct>();
    final repo = _Catalog()..pending = pending;
    await _mount(tester, _products(repo));
    await _pause(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (w) => w is IconButton && w.tooltip == 'Refresh products',
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'History'),
          )
          .onPressed,
      isNull,
    );
    pending.complete(_reviewed());
    await tester.pumpAndSettle();
    expect(repo.reviews, 1);
  });
  testWidgets('catalog history failure releases controls and permits retry', (
    tester,
  ) async {
    final repo = _Catalog()..historyFailure = _offline;
    await _mount(tester, _products(repo));
    await _tap(tester, find.text('History'));
    expect(tester.takeException(), isNull);
    repo.historyFailure = null;
    await _tap(tester, find.text('History'));
    expect(find.text('No catalog change events yet.'), findsOneWidget);
  });
  testWidgets('category load Retry and failed creation preserve draft', (
    tester,
  ) async {
    final repo = _Catalog()..categoryFailure = _offline;
    await _mount(tester, _products(repo));
    await _tap(tester, find.byTooltip('Categories'));
    expect(find.text('Retry categories'), findsOneWidget);
    repo.categoryFailure = null;
    await _tap(tester, find.text('Retry categories'));
    await _tap(tester, find.byTooltip('Add category'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Category name'),
      'Groceries',
    );
    await _reason(tester);
    repo.addFailure = _offline;
    await _tap(tester, _dialogButton('Add'));
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.textContaining('Your edits are retained'), findsOneWidget);
    repo.addFailure = null;
    final pending = Completer<CampusAdminCategory>();
    repo.pendingCategory = pending;
    await tester.tap(_dialogButton('Add'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Add category'), findsOneWidget);
    pending.complete(
      const CampusAdminCategory(
        id: 'new',
        name: 'Groceries',
        sortOrder: 1,
        isActive: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Groceries'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'failed category toggle retains reason and last confirmed visibility',
    (tester) async {
      final repo = _Catalog()..toggleFailure = _offline;
      await _mount(tester, _products(repo));
      await _tap(tester, find.byTooltip('Categories'));
      await _tap(tester, find.byType(SwitchListTile));
      await _reason(tester);
      await _tap(tester, _dialogButton('Deactivate'));
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Visible to staff'), findsOneWidget);
      repo.toggleFailure = null;
      await _tap(tester, _dialogButton('Deactivate'));
      expect(find.text('Hidden from staff'), findsOneWidget);
      expect(repo.toggles, 2);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('order Retry preserves supplier and status filters', (
    tester,
  ) async {
    final repo = _Orders();
    await _mount(tester, _orders(repo));
    await tester.enterText(find.byType(TextField), ' supplier ');
    repo.failure = _offline;
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Placed'));
    repo.failure = null;
    await _tap(tester, find.text('Retry'));
    expect(repo.filter, 'placed');
    expect(repo.supplier, 'supplier');
    expect(find.text('CK-demo'), findsOneWidget);
  });
  testWidgets('order override failure retains reason until confirmed success', (
    tester,
  ) async {
    final repo = _Orders()..updateFailure = _offline;
    await _mount(tester, _orders(repo));
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Placed'));
    await _tap(tester, find.text('Move to Accepted'));
    await _reason(tester);
    await _tap(tester, _dialogButton('Move to Accepted'));
    expect(find.text('Verified'), findsOneWidget);
    expect(find.textContaining('Your edits are retained'), findsOneWidget);
    repo.updateFailure = null;
    await _tap(tester, _dialogButton('Move to Accepted'));
    expect(repo.updates, 2);
    expect(find.text('CK-demo'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('pending override blocks closing refresh and repeat submission', (
    tester,
  ) async {
    final pending = Completer<CampusOrder>();
    final repo = _Orders()..pending = pending;
    await _mount(tester, _orders(repo));
    await _tap(tester, find.text('Move to Accepted'));
    await _reason(tester);
    await tester.tap(_dialogButton('Move to Accepted'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (w) => w is IconButton && w.tooltip == 'Refresh orders',
              skipOffstage: false,
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
    pending.complete(_order('accepted'));
    await tester.pumpAndSettle();
    expect(repo.updates, 1);
    expect(find.byType(AlertDialog), findsNothing);
  });
  testWidgets('reason validation and cancellation issue no override', (
    tester,
  ) async {
    final repo = _Orders();
    await _mount(tester, _orders(repo));
    await _tap(tester, find.text('Move to Accepted'));
    await _tap(tester, _dialogButton('Move to Accepted'));
    expect(
      find.text('Enter a reason of at least 3 characters.'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Cancel'));
    expect(repo.updates, 0);
    expect(tester.takeException(), isNull);
  });
  testWidgets('order history can recover after offline failure', (
    tester,
  ) async {
    final repo = _Orders()..historyFailure = _offline;
    await _mount(tester, _orders(repo));
    await _tap(tester, find.text('History'));
    expect(tester.takeException(), isNull);
    repo.historyFailure = null;
    await _tap(tester, find.text('History'));
    expect(find.text('No status events found.'), findsOneWidget);
  });
  for (final code in [401, 403, 503]) {
    for (final product in [true, false]) {
      testWidgets('${product ? 'catalog' : 'orders'} reports status $code', (
        tester,
      ) async {
        final error = CampusApiException('Service failure', statusCode: code);
        await _mount(
          tester,
          product
              ? _products(_Catalog()..failure = error)
              : _orders(_Orders()..failure = error),
        );
        expect(find.text(code == 401 ? 'Sign in' : 'Retry'), findsOneWidget);
        expect(
          find.textContaining(
            code == 401
                ? 'session has expired'
                : code == 403
                ? 'access is unavailable'
                : 'temporarily unavailable',
          ),
          findsOneWidget,
        );
      });
    }
  }
  for (final product in [true, false]) {
    testWidgets('${product ? 'catalog' : 'orders'} fits narrow phone', (
      tester,
    ) async {
      await _mount(
        tester,
        product ? _products(_Catalog()) : _orders(_Orders()),
      );
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (!product) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      await _tap(tester, find.text(product ? 'Pause' : 'Move to Accepted'));
      expect(tester.takeException(), isNull);
      await _tap(tester, find.text('Cancel'));
      expect(tester.takeException(), isNull);
    });
  }
}
