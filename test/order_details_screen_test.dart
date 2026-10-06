import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/orders/data/staff_order_repository.dart';
import 'package:campus_kart/features/orders/order_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _initialOrder = CampusOrder(
  id: 'order-1',
  orderReference: 'CK-001',
  status: 'placed',
  pickupLocation: 'Campus counter',
  pickupWindow: 'Tomorrow',
  totalMinor: 1500,
  createdAt: DateTime.utc(2026, 10, 6),
);

class _OrderRepository extends StaffOrderRepository {
  _OrderRepository(this.responses);

  final List<Object> responses;
  int calls = 0;

  @override
  Future<CampusOrder> get(String sessionToken, String orderId) async {
    expect(sessionToken, 'staff-token');
    expect(orderId, 'order-1');
    final response = responses[calls++];
    if (response is CampusOrder) return response;
    throw response;
  }
}

Widget _screen(_OrderRepository repository) => MaterialApp(
  home: OrderDetailsScreen(
    order: _initialOrder,
    repository: repository,
    sessionToken: () async => 'staff-token',
  ),
);

void main() {
  testWidgets('retry loads current order after a connection failure', (
    tester,
  ) async {
    final currentOrder = CampusOrder(
      id: 'order-1',
      orderReference: 'CK-001',
      status: 'ready',
      pickupLocation: 'Campus counter',
      pickupWindow: 'Tomorrow',
      totalMinor: 1500,
      createdAt: DateTime.utc(2026, 10, 6),
    );
    final repository = _OrderRepository([
      const SocketException('offline'),
      currentOrder,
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

  testWidgets('expired session has a clear order details message', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(
        _OrderRepository([
          const CampusApiException('expired', statusCode: 401),
        ]),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Your session has expired. Sign in again to view this order.'),
      findsOneWidget,
    );
  });

  testWidgets('server failure has a clear order details message', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(
        _OrderRepository([
          const CampusApiException('unavailable', statusCode: 503),
        ]),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Order details are temporarily unavailable. Retry when the service is ready.',
      ),
      findsOneWidget,
    );
  });
}
