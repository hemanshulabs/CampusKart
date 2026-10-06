import 'dart:async';
import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/orders/data/staff_order_repository.dart';
import 'package:campus_kart/features/orders/order_tracking_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CampusOrder _order(String status) => CampusOrder(
  id: 'order-1',
  orderReference: 'CK-001',
  status: status,
  pickupLocation: 'Campus counter',
  pickupWindow: 'Tomorrow',
  totalMinor: 1500,
  createdAt: DateTime.utc(2026, 10, 6),
);

class _OrderRepository extends StaffOrderRepository {
  _OrderRepository(this.responses);

  final List<FutureOr<CampusOrder> Function()> responses;
  int calls = 0;

  @override
  Future<CampusOrder> get(String sessionToken, String orderId) async {
    expect(sessionToken, 'staff-token');
    expect(orderId, 'order-1');
    return await responses[calls++]();
  }

  @override
  Future<CampusOrder> cancel(String sessionToken, String orderId) async {
    throw const SocketException('offline');
  }
}

Widget _screen(_OrderRepository repository) => MaterialApp(
  home: OrderTrackingScreen(
    order: _order('placed'),
    repository: repository,
    sessionToken: () async => 'staff-token',
  ),
);

void main() {
  testWidgets('tracking waits for live status before showing cancellation', (
    tester,
  ) async {
    final pending = Completer<CampusOrder>();
    final repository = _OrderRepository([() => pending.future]);
    await tester.pumpWidget(_screen(repository));
    await tester.pump();

    expect(find.text('Cancel order'), findsNothing);
    expect(find.bySemanticsLabel('Loading order tracking'), findsOneWidget);

    pending.complete(_order('accepted'));
    await tester.pumpAndSettle();

    expect(repository.calls, 1);
    expect(find.text('Order accepted'), findsWidgets);
    expect(find.text('Cancel order'), findsNothing);
  });

  testWidgets('tracking retry recovers after an offline load', (tester) async {
    final repository = _OrderRepository([
      () => throw const SocketException('offline'),
      () => _order('ready'),
    ]);
    await tester.pumpWidget(_screen(repository));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(repository.calls, 2);
    expect(find.text('Ready for pickup'), findsWidgets);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('tracking identifies an expired session', (tester) async {
    await tester.pumpWidget(
      _screen(
        _OrderRepository([
          () => throw const CampusApiException('expired', statusCode: 401),
        ]),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Your session has expired. Sign in again to track this order.'),
      findsOneWidget,
    );
    expect(find.text('Cancel order'), findsNothing);
  });

  testWidgets('tracking identifies a service failure', (tester) async {
    await tester.pumpWidget(
      _screen(
        _OrderRepository([
          () => throw const CampusApiException('down', statusCode: 503),
        ]),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Order tracking is temporarily unavailable. Retry when the service is ready.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('failed cancellation does not report the order as cancelled', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(_OrderRepository([() => _order('placed')])),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Cancel order'), 200);
    await tester.tap(find.text('Cancel order'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel order'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Unable to confirm cancellation. Reconnect and refresh the order status before trying again.',
      ),
      findsOneWidget,
    );
    expect(find.text('This order has been cancelled.'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
