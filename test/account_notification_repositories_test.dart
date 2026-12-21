import 'dart:async';

import 'package:campus_kart/core/auth/campus_account.dart';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/notifications/campus_notification.dart';
import 'package:campus_kart/features/auth/data/campus_account_repository.dart';
import 'package:campus_kart/features/home/data/notification_repository.dart';
import 'package:campus_kart/features/home/staff_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAccountApiClient extends CampusApiClient {
  _FakeAccountApiClient({this.displayName = 'Campus Staff'});

  final String? displayName;
  String? seenToken;

  @override
  Future<CampusAccount> getCurrentAccount(String sessionToken) async {
    seenToken = sessionToken;
    return CampusAccount(
      clerkUserId: 'staff-1',
      role: CampusRole.staff,
      status: 'active',
      displayName: displayName,
    );
  }
}

class _FakeNotificationApiClient extends CampusApiClient {
  String? markedId;

  @override
  Future<List<CampusNotification>> getNotifications(
    String sessionToken,
  ) async => [
    CampusNotification(
      id: 'notice-1',
      orderId: 'order-1',
      title: 'Order ready',
      body: 'Ready for pickup',
      isRead: false,
      createdAt: DateTime.utc(2026, 10, 6),
    ),
  ];

  @override
  Future<void> markNotificationRead(
    String sessionToken,
    String notificationId,
  ) async {
    markedId = notificationId;
  }
}

void main() {
  test('cold start timeout retries once with a fresh session token', () async {
    final client = _FakeAccountApiClient();
    final repository = CampusAccountRepository(apiClient: client);
    var attempts = 0;
    final account = await repository.restore(() async {
      if (++attempts == 1) throw TimeoutException('cold start');
      return 'refreshed-token';
    });
    expect(attempts, 2);
    expect(client.seenToken, 'refreshed-token');
    expect(account.role, CampusRole.staff);
  });

  test('restore stops after two timeouts and immediately on denial', () async {
    final repository = CampusAccountRepository(
      apiClient: _FakeAccountApiClient(),
    );
    for (final error in [
      TimeoutException('offline'),
      const CampusApiException('denied', statusCode: 403),
      const CampusApiException('expired', statusCode: 401),
    ]) {
      var calls = 0;
      await expectLater(
        repository.restore(() async {
          calls++;
          throw error;
        }),
        throwsA(same(error)),
      );
      expect(calls, error is TimeoutException ? 2 : 1);
    }
  });
  for (final code in [401, 403, 503]) {
    testWidgets(
      'profile handles status $code without showing stale account data',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: StaffProfileScreen(
              sessionToken: () async =>
                  throw CampusApiException('failed', statusCode: code),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(code == 401 ? 'Sign in' : 'Retry'), findsOneWidget);
        expect(find.text('Approved Staff'), findsNothing);
      },
    );
  }
  test('account repository returns server-owned staff identity', () async {
    final api = _FakeAccountApiClient();

    final account = await CampusAccountRepository(
      apiClient: api,
    ).current('session-token');

    expect(account.displayName, 'Campus Staff');
    expect(account.role, CampusRole.staff);
    expect(api.seenToken, 'session-token');
  });

  test('notification repository forwards reads and read updates', () async {
    final api = _FakeNotificationApiClient();
    final repository = NotificationRepository(apiClient: api);

    final notifications = await repository.list('session-token');
    await repository.markRead('session-token', notifications.single.id);

    expect(notifications.single.title, 'Order ready');
    expect(api.markedId, 'notice-1');
  });

  testWidgets('staff profile displays server identity, not sample staff data', (
    tester,
  ) async {
    final repository = CampusAccountRepository(
      apiClient: _FakeAccountApiClient(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: StaffProfileScreen(
          accountRepository: repository,
          sessionToken: () async => 'session-token',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Campus Staff'), findsOneWidget);
    expect(find.text('Approved Staff'), findsOneWidget);
    expect(find.text('A. Kumar'), findsNothing);
    expect(find.text('a.kumar@kkwagh.edu.in'), findsNothing);
  });

  testWidgets('staff profile uses neutral name without profile details', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: StaffProfileScreen(
          accountRepository: CampusAccountRepository(
            apiClient: _FakeAccountApiClient(displayName: null),
          ),
          sessionToken: () async => 'session-token',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Staff member'), findsOneWidget);
    expect(
      find.text('Account details are managed by the college'),
      findsOneWidget,
    );
    expect(find.text('Approved Staff'), findsOneWidget);
  });
}
