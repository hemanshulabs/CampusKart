import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/orders/data/order_support_repository.dart';
import 'package:campus_kart/features/orders/domain/campus_support_request.dart';
import 'package:campus_kart/features/orders/help_support_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends OrderSupportRepository {
  Object? loadFailure;
  bool failSubmit = false;
  int submissions = 0;

  @override
  Future<OrderSupportSnapshot> load(String sessionToken) async {
    expect(sessionToken, 'staff-token');
    if (loadFailure != null) throw loadFailure!;
    return OrderSupportSnapshot(
      orders: [
        CampusOrder(
          id: 'order-1',
          orderReference: 'CK-001',
          status: 'completed',
          pickupLocation: 'Campus counter',
          pickupWindow: 'Today',
          totalMinor: 1500,
          createdAt: DateTime.utc(2026, 10, 6),
        ),
      ],
      requests: const [],
    );
  }

  @override
  Future<CampusSupportRequest> submit(
    String sessionToken, {
    required String orderId,
    required String issueType,
    required String message,
  }) async {
    expect(sessionToken, 'staff-token');
    expect(orderId, 'order-1');
    expect(message, 'One item is missing from my order.');
    submissions++;
    if (failSubmit) throw const SocketException('offline');
    return CampusSupportRequest(
      reference: 'SUP-001',
      orderId: orderId,
      orderReference: 'CK-001',
      issueType: issueType,
      message: message,
      status: 'open',
      createdAt: DateTime.utc(2026, 10, 6),
    );
  }
}

Widget _screen(_Repository repository) => MaterialApp(
  home: HelpSupportScreen(
    repository: repository,
    sessionToken: () async => 'staff-token',
  ),
);

void main() {
  testWidgets('support load can recover after connection loss', (tester) async {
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
    expect(find.text('Order #CK-001'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets(
    'failed submission keeps the draft and retry saves the reference',
    (tester) async {
      final repository = _Repository()..failSubmit = true;
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byType(TextField),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.byType(TextField),
        'One item is missing from my order.',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Submit Request'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Submit Request'));
      await tester.pumpAndSettle();
      expect(
        find.text('Unable to submit your request. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Request Submitted'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'One item is missing from my order.',
      );
      repository.failSubmit = false;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Request'));
      await tester.pumpAndSettle();
      expect(repository.submissions, 2);
      expect(find.text('Request Submitted'), findsOneWidget);
      expect(find.textContaining('SUP-001'), findsOneWidget);
    },
  );

  for (final entry in {
    401:
        'Your session has expired. Sign in again to view your support requests.',
    503: 'Support is temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('support explains status ${entry.key}', (tester) async {
      final repository = _Repository()
        ..loadFailure = CampusApiException('failed', statusCode: entry.key);
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
    });
  }
}
