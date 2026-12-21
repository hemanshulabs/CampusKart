import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/notifications/campus_notification.dart';
import 'package:campus_kart/core/notifications/push_notifications.dart';
import 'package:campus_kart/features/home/data/notification_repository.dart';
import 'package:campus_kart/features/home/notifications_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends NotificationRepository {
  Object? loadFailure;
  bool failRead = false;
  int loads = 0;
  final notifications = [
    CampusNotification(
      id: 'notice-1',
      orderId: 'order-1',
      title: 'Ready for pickup',
      body: 'Your order is ready.',
      isRead: false,
      createdAt: DateTime.utc(2026, 10, 6),
    ),
  ];

  @override
  Future<List<CampusNotification>> list(String sessionToken) async {
    expectSync(sessionToken, 'staff-token');
    loads++;
    if (loadFailure != null) throw loadFailure!;
    return notifications;
  }

  @override
  Future<void> markRead(String sessionToken, String notificationId) async {
    expect(sessionToken, 'staff-token');
    expect(notificationId, 'notice-1');
    if (failRead) throw const SocketException('offline');
  }
}

Widget _screen(_Repository repository) => MaterialApp(
  home: NotificationsScreen(
    repository: repository,
    sessionToken: () async => 'staff-token',
  ),
);

void main() {
  testWidgets(
    'a visible inbox refreshes on push and releases its callback on close',
    (tester) async {
      final repository = _Repository();
      final push = PushNotifications();
      await tester.pumpWidget(
        MaterialApp(
          home: NotificationsScreen(
            sessionToken: () async => 'staff-token',
            repository: repository,
            push: push,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.loads, 1);
      repository.notifications.clear();
      expect(push.refreshVisibleInbox!(), isTrue);
      await tester.pumpAndSettle();
      expect(repository.loads, 2);
      expect(find.text('No order updates yet'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(push.refreshVisibleInbox, isNull);
      await push.dispose();
    },
  );
  testWidgets(
    'missing Firebase setup explains the gap without breaking the inbox',
    (tester) async {
      await tester.pumpWidget(_screen(_Repository()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Enable Android push notifications'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Push notifications still need setup. Your in-app order inbox remains available.',
        ),
        findsOneWidget,
      );
      expect(find.text('Ready for pickup'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('retry recovers the inbox after connection loss', (tester) async {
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
    expect(repository.loads, 2);
    expect(find.text('Ready for pickup'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('failed read update stays unread and can be retried', (
    tester,
  ) async {
    final repository = _Repository()..failRead = true;
    await tester.pumpWidget(_screen(repository));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ready for pickup'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Unable to mark this update as read. Reconnect and tap it again.',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.notifications_active_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
    repository.failRead = false;
    await tester.tap(find.text('Ready for pickup'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.notifications_active_rounded), findsNothing);
  });

  for (final entry in {
    401: 'Your session has expired. Sign in again to view your notifications.',
    503:
        'Notifications are temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('inbox explains status ${entry.key}', (tester) async {
      final repository = _Repository()
        ..loadFailure = CampusApiException('failed', statusCode: entry.key);
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Ready for pickup'), findsNothing);
    });
  }

  testWidgets('empty inbox displays its empty state', (tester) async {
    final repository = _Repository()..notifications.clear();
    await tester.pumpWidget(_screen(repository));
    await tester.pumpAndSettle();
    expect(find.text('No order updates yet'), findsOneWidget);
  });
}
