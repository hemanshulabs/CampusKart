import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/supplier/data/supplier_workspace_repository.dart';
import 'package:campus_kart/features/supplier/supplier_order_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CampusOrder _order(String status) => CampusOrder(
  id: 'order-1',
  orderReference: 'CK-001',
  status: status,
  pickupLocation: 'Campus counter',
  pickupWindow: 'Today',
  totalMinor: 1500,
  createdAt: DateTime.utc(2026, 10, 6),
);

class _Repository extends SupplierWorkspaceRepository {
  Object? loadFailure;
  bool failUpdate = false;

  @override
  Future<CampusOrder> assignedOrder(String token, String orderId) async {
    expect(token, 'supplier-token');
    expect(orderId, 'order-1');
    if (loadFailure != null) throw loadFailure!;
    return _order('accepted');
  }

  @override
  Future<CampusOrder> advanceOrder(String token, CampusOrder order) async {
    expect(token, 'supplier-token');
    if (failUpdate) throw const SocketException('offline');
    return _order('preparing');
  }
}

Widget _screen(_Repository repository) => MaterialApp(
  home: SupplierOrderDetailsScreen(
    orderId: 'order-1',
    repository: repository,
    sessionToken: () async => 'supplier-token',
  ),
);

void main() {
  testWidgets('assigned order retries after a connection failure', (
    tester,
  ) async {
    final repository = _Repository()
      ..loadFailure = const SocketException('offline');
    await tester.pumpWidget(_screen(repository));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
      ),
      findsOneWidget,
    );
    repository.loadFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Accepted'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets(
    'connection failure releases the update button and preserves status',
    (tester) async {
      final repository = _Repository()..failUpdate = true;
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Mark Preparing'), 200);
      await tester.tap(find.text('Mark Preparing'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Unable to confirm the status update. Reconnect and refresh this order before trying again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Updating order...'), findsNothing);
      expect(tester.takeException(), isNull);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Mark Preparing'),
            )
            .onPressed,
        isNotNull,
      );

      repository.failUpdate = false;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark Preparing'));
      await tester.pumpAndSettle();
      expect(find.text('Mark Ready'), findsOneWidget);
      expect(find.text('Order marked preparing.'), findsOneWidget);
    },
  );

  for (final entry in {
    401: 'Your session has expired. Sign in again to view this assigned order.',
    403:
        'You no longer have access to this assigned order. Contact the CampusKart administrator.',
    503:
        'Assigned order details are temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('assigned order explains status ${entry.key}', (tester) async {
      final repository = _Repository()
        ..loadFailure = CampusApiException('failed', statusCode: entry.key);
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Mark Preparing'), findsNothing);
    });
  }
}
