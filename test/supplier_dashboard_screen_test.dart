import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/supplier/data/supplier_workspace_repository.dart';
import 'package:campus_kart/features/supplier/supplier_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends SupplierWorkspaceRepository {
  Object? failure;
  bool failAdvance = false;
  String current = 'accepted';
  String? rejection;

  @override
  Future<CampusOrder> reject(
    String token,
    CampusOrder order,
    String reason,
  ) async {
    rejection = reason;
    current = 'rejected';
    return (await assignedOrders(token)).single;
  }

  @override
  Future<List<CampusOrder>> assignedOrders(String token) async {
    expect(token, 'supplier-token');
    if (failure != null) throw failure!;
    return [
      CampusOrder(
        id: 'order-1',
        orderReference: 'CK-001',
        status: current,
        pickupLocation: 'Campus counter',
        pickupWindow: 'Today',
        totalMinor: 1500,
        createdAt: DateTime.utc(2026, 10, 6),
      ),
    ];
  }

  @override
  Future<CampusOrder> advanceOrder(String token, CampusOrder order) async {
    if (failAdvance) throw const SocketException('offline');
    return CampusOrder(
      id: order.id,
      orderReference: order.orderReference,
      status: 'preparing',
      pickupLocation: order.pickupLocation,
      pickupWindow: order.pickupWindow,
      totalMinor: order.totalMinor,
      createdAt: order.createdAt,
    );
  }
}

Widget _screen(_Repository repository) => MaterialApp(
  home: SupplierDashboardScreen(
    repository: repository,
    sessionToken: () async => 'supplier-token',
  ),
);

void main() {
  testWidgets('new supplier order can be rejected only with a reason', (
    tester,
  ) async {
    final repo = _Repository()..current = 'placed';
    await tester.pumpWidget(_screen(repo));
    await tester.pumpAndSettle();
    expect(find.text('Accept order'), findsOneWidget);
    await tester.tap(find.text('Reject order'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final action = find.widgetWithText(FilledButton, 'Reject order');
    expect(tester.widget<FilledButton>(action).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'Sold out');
    await tester.pump();
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(repo.rejection, 'Sold out');
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('Accept order'), findsNothing);
  });
  testWidgets('pickup requires explicit supplier confirmation', (tester) async {
    final repo = _Repository()..current = 'ready';
    await tester.pumpWidget(_screen(repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm collection'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Paid and collected'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
  });
  testWidgets('supplier dashboard hides back arrow above an existing route', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/supplier',
        routes: {
          '/': (_) => const Scaffold(body: Text('Previous screen')),
          '/supplier': (_) => SupplierDashboardScreen(
            repository: _Repository(),
            sessionToken: () async => 'supplier-token',
          ),
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(
      Navigator.of(
        tester.element(find.byType(SupplierDashboardScreen)),
      ).canPop(),
      isTrue,
    );
    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('Products'), findsOneWidget);
    expect(find.byTooltip('Supplier profile'), findsOneWidget);
  });

  testWidgets('supplier queue retries after a connection failure', (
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
    expect(find.text('CK-001'), findsOneWidget);
    expect(find.text('Mark preparing'), findsOneWidget);
  });

  testWidgets(
    'failed advancement retains status and subsequent update succeeds',
    (tester) async {
      final repository = _Repository()..failAdvance = true;
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark preparing'));
      await tester.pumpAndSettle();
      expect(find.text('Accepted'), findsOneWidget);
      expect(
        find.text(
          'Unable to confirm the status update. Reconnect and refresh assigned orders before trying again.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      repository.failAdvance = false;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark preparing'));
      await tester.pumpAndSettle();
      expect(find.text('Preparing'), findsOneWidget);
      expect(find.text('Mark ready'), findsOneWidget);
    },
  );

  for (final entry in {
    401: 'Your session has expired. Sign in again to view assigned orders.',
    403:
        'Supplier access is unavailable. Contact the CampusKart administrator.',
    503:
        'Assigned orders are temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('supplier queue explains status ${entry.key}', (tester) async {
      final repository = _Repository()
        ..failure = CampusApiException('failed', statusCode: entry.key);
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Mark preparing'), findsNothing);
    });
  }
}
