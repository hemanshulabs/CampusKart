import 'dart:async';
import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/admin/admin_audit_log_screen.dart';
import 'package:campus_kart/features/admin/admin_order_oversight_screen.dart';
import 'package:campus_kart/features/admin/data/admin_order_repository.dart';
import 'package:campus_kart/features/auth/get_started_screen.dart';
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

class _Repository extends AdminOrderRepository {
  Object? failure;
  bool failUpdate = false;
  bool empty = false;
  Completer<List<CampusOrder>>? pending;

  @override
  Future<List<CampusOrder>> list(
    String token, {
    String? status,
    String? supplierId,
    String? from,
    String? to,
    String? issue,
  }) async {
    expect(token, 'admin-token');
    if (failure != null) throw failure!;
    if (pending != null) return pending!.future;
    return empty ? [] : [_order('placed')];
  }

  @override
  Future<CampusOrder> advance(
    String token,
    CampusOrder order, {
    required String reason,
  }) async {
    expect(token, 'admin-token');
    expect(reason, isNotEmpty);
    if (failUpdate) throw const SocketException('offline');
    return _order('accepted');
  }
}

Widget _screen(_Repository repository, {Future<void> Function()? signOut}) =>
    MaterialApp(
      home: AdminOrderOversightScreen(
        repository: repository,
        sessionToken: () async => 'admin-token',
        signOut: signOut,
      ),
    );

void main() {
  testWidgets('admin dashboard hides back arrow above an existing route', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/admin',
        routes: {
          '/': (_) => const Scaffold(body: Text('Previous screen')),
          '/admin': (_) => AdminOrderOversightScreen(
            repository: _Repository(),
            sessionToken: () async => 'admin-token',
          ),
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(
      Navigator.of(
        tester.element(find.byType(AdminOrderOversightScreen)),
      ).canPop(),
      isTrue,
    );
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('Sign out'), findsOneWidget);
    await tester.tap(find.byTooltip('Administrator tools'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audit log'));
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(AdminOrderOversightScreen), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('admin sign out clears the entire navigation stack', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/admin',
        routes: {
          '/': (_) => const Scaffold(body: Text('Previous screen')),
          '/admin': (_) => AdminOrderOversightScreen(
            repository: _Repository(),
            sessionToken: () async => 'admin-token',
            signOut: () async {
              calls++;
            },
          ),
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.byType(GetStartedScreen), findsOneWidget);
    expect(find.byType(AdminOrderOversightScreen), findsNothing);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );
  });

  testWidgets('admin sign out remains available on failure and permits retry', (
    tester,
  ) async {
    var fail = true;
    var calls = 0;
    await tester.pumpWidget(
      _screen(
        _Repository()
          ..failure = const CampusApiException('expired', statusCode: 401),
        signOut: () async {
          calls++;
          if (fail) throw const SocketException('offline');
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Unable to sign out. Please try again.'), findsOneWidget);
    expect(find.byType(AdminOrderOversightScreen), findsOneWidget);
    expect(find.byType(GetStartedScreen), findsNothing);
    fail = false;
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byType(GetStartedScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'pending sign out prevents duplicate attempts and admin actions',
    (tester) async {
      final pending = Completer<void>();
      var calls = 0;
      await tester.pumpWidget(
        _screen(
          _Repository(),
          signOut: () async {
            calls++;
            await pending.future;
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(calls, 1);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Signing out...'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<PopupMenuButton<String>>(
              find.byType(PopupMenuButton<String>),
            )
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Move to accepted'),
            )
            .onPressed,
        isNull,
      );
      pending.complete();
      await tester.pumpAndSettle();
      expect(find.byType(GetStartedScreen), findsOneWidget);
    },
  );

  testWidgets('admin can sign out while orders are loading', (tester) async {
    final pending = Completer<List<CampusOrder>>();
    await tester.pumpWidget(
      _screen(_Repository()..pending = pending, signOut: () async {}),
    );
    await tester.pump();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.byType(GetStartedScreen), findsOneWidget);
    pending.complete([_order('placed')]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('order oversight retries after connection loss', (tester) async {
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
    expect(find.text('Move to accepted'), findsOneWidget);
  });

  testWidgets('failed advancement retains status and allows later success', (
    tester,
  ) async {
    final repository = _Repository()..failUpdate = true;
    await tester.pumpWidget(_screen(repository));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to accepted'));
    await tester.pumpAndSettle();
    expect(find.text('Placed'), findsOneWidget);
    expect(
      find.text(
        'Unable to confirm the status update. Reconnect and refresh orders before trying again.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    repository.failUpdate = false;
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to accepted'));
    await tester.pumpAndSettle();
    expect(find.text('Accepted'), findsOneWidget);
    expect(find.text('Move to preparing'), findsOneWidget);
  });

  testWidgets('administrator tools fit a narrow phone and open the audit log', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_screen(_Repository()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Administrator tools'));
    await tester.pumpAndSettle();
    for (final label in [
      'Audit log',
      'Payment reconciliation',
      'Order management',
      'Product management',
      'Supplier approvals',
      'Account access',
      'Catalog review',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('Audit log'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminAuditLogScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty oversight shows the existing empty state', (tester) async {
    await tester.pumpWidget(_screen(_Repository()..empty = true));
    await tester.pumpAndSettle();
    expect(find.text('No orders to oversee.'), findsOneWidget);
  });

  for (final entry in {
    401: 'Your session has expired. Sign in again to oversee orders.',
    403:
        'Administrator access is unavailable. Contact the CampusKart administrator.',
    503:
        'Order oversight is temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('oversight explains status ${entry.key}', (tester) async {
      final repository = _Repository()
        ..failure = CampusApiException('failed', statusCode: entry.key);
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Move to accepted'), findsNothing);
    });
  }
}
