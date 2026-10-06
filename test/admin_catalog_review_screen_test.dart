import 'dart:async';
import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/catalog/campus_catalog_review_product.dart';
import 'package:campus_kart/features/admin/admin_catalog_review_screen.dart';
import 'package:campus_kart/features/admin/data/admin_catalog_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CampusCatalogReviewProduct _product(
  String id,
  String name, {
  String status = 'pending_review',
}) => CampusCatalogReviewProduct(
  id: id,
  supplierId: 'supplier-1',
  categoryId: 'stationery',
  name: name,
  priceMinor: 1500,
  unit: 'piece',
  stockQuantity: 8,
  status: status,
  isAvailable: false,
);

class _Repository extends AdminCatalogRepository {
  Object? failure;
  bool failReview = false;
  int decisions = 0;
  Completer<CampusCatalogReviewProduct>? pending;

  @override
  Future<List<CampusCatalogReviewProduct>> reviewQueue(String token) async {
    expect(token, 'admin-token');
    if (failure != null) throw failure!;
    return [_product('pen', 'Blue Pen'), _product('notebook', 'Notebook')];
  }

  @override
  Future<CampusCatalogReviewProduct> reviewProduct(
    String token,
    String id,
    String action,
  ) async {
    expect(token, 'admin-token');
    expect(id, 'pen');
    expect(action, 'approve');
    decisions++;
    if (failReview) throw const SocketException('offline');
    return pending != null
        ? await pending!.future
        : _product('pen', 'Blue Pen', status: 'published');
  }
}

Widget _screen(_Repository repository) => MaterialApp(
  home: AdminCatalogReviewScreen(
    repository: repository,
    sessionToken: () async => 'admin-token',
  ),
);

Future<void> _approve(WidgetTester tester) async {
  await tester.tap(find.text('Approve').first);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, 'Approve'),
    ),
  );
}

void main() {
  testWidgets('review queue Retry recovers after connection loss', (
    tester,
  ) async {
    final repository = _Repository()
      ..failure = const SocketException('offline');
    await tester.pumpWidget(_screen(repository));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
      ),
      findsOneWidget,
    );
    repository.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Blue Pen'), findsOneWidget);
    expect(find.text('Notebook'), findsOneWidget);
  });

  testWidgets(
    'failed review keeps the item and permits later confirmed approval',
    (tester) async {
      final repository = _Repository()..failReview = true;
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      await _approve(tester);
      await tester.pumpAndSettle();
      expect(find.text('Blue Pen'), findsOneWidget);
      expect(
        find.text(
          'Unable to confirm the review decision. Reconnect and refresh the queue before trying again.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      repository.failReview = false;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await _approve(tester);
      await tester.pumpAndSettle();
      expect(repository.decisions, 2);
      expect(find.text('Blue Pen'), findsNothing);
      expect(find.text('Notebook'), findsOneWidget);
      expect(find.text('Product approved.'), findsOneWidget);
    },
  );

  testWidgets(
    'cancelled confirmation sends no decision and releases controls',
    (tester) async {
      final repository = _Repository();
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reject').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repository.decisions, 0);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Approve').first,
            )
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('pending decision disables refresh and other product decisions', (
    tester,
  ) async {
    final pending = Completer<CampusCatalogReviewProduct>();
    final repository = _Repository()..pending = pending;
    await tester.pumpWidget(_screen(repository));
    await tester.pumpAndSettle();
    await _approve(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButton &&
                  widget.tooltip == 'Refresh review queue',
            ),
          )
          .onPressed,
      isNull,
    );
    for (final button in tester.widgetList<OutlinedButton>(
      find.byType(OutlinedButton),
    )) {
      expect(button.onPressed, isNull);
    }
    pending.complete(_product('pen', 'Blue Pen', status: 'published'));
    await tester.pumpAndSettle();
    expect(repository.decisions, 1);
    expect(find.text('Blue Pen'), findsNothing);
  });

  for (final entry in {
    401: 'Your session has expired. Sign in again to review the catalog.',
    403:
        'Catalog review access is unavailable. Contact the CampusKart administrator.',
    503:
        'Catalog review is temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('catalog review explains status ${entry.key}', (tester) async {
      final repository = _Repository()
        ..failure = CampusApiException('failed', statusCode: entry.key);
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Approve'), findsNothing);
    });
  }
}
