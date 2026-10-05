import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/orders/data/staff_order_repository.dart';
import 'package:campus_kart/features/orders/order_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _OrderRepository extends StaffOrderRepository {
  _OrderRepository({this.failure});

  final Object? failure;

  @override
  Future<List<CampusOrder>> list(String sessionToken) async {
    if (failure != null) throw failure!;
    return const [];
  }
}

Widget _screen(StaffOrderRepository repository) {
  return MaterialApp(
    home: OrderHistoryScreen(
      repository: repository,
      sessionToken: () async => 'staff-token',
    ),
  );
}

void main() {
  testWidgets('order history renders the empty state', (tester) async {
    await tester.pumpWidget(_screen(_OrderRepository()));
    await tester.pumpAndSettle();

    expect(find.text('No orders yet'), findsOneWidget);
  });

  testWidgets('order history explains offline access and offers retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(_OrderRepository(failure: const SocketException('offline'))),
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

  testWidgets('order history explains service failures', (tester) async {
    await tester.pumpWidget(
      _screen(
        _OrderRepository(
          failure: const CampusApiException('service down', statusCode: 503),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Your orders are temporarily unavailable. Retry when the service is ready.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('order history explains an expired session', (tester) async {
    await tester.pumpWidget(
      _screen(
        _OrderRepository(
          failure: const CampusApiException('expired', statusCode: 401),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Your session has expired. Sign in again to view your orders.'),
      findsOneWidget,
    );
  });
}
