import 'dart:io';

import 'package:campus_kart/core/auth/campus_account.dart';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/features/auth/get_started_screen.dart';
import 'package:campus_kart/features/supplier/data/supplier_workspace_repository.dart';
import 'package:campus_kart/features/supplier/supplier_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends SupplierWorkspaceRepository {
  Object? failure;
  CampusRole role = CampusRole.supplier;

  @override
  Future<CampusAccount> account(String token) async {
    expect(token, 'supplier-token');
    if (failure != null) throw failure!;
    return CampusAccount(
      clerkUserId: 'test-user',
      role: role,
      status: 'active',
      displayName: 'Test Supplier',
      supplierId: 'supplier-1',
    );
  }
}

Widget _screen(_Repository repository, {Future<void> Function()? signOut}) =>
    MaterialApp(
      home: SupplierProfileScreen(
        repository: repository,
        sessionToken: () async => 'supplier-token',
        signOut: signOut,
      ),
    );

void main() {
  testWidgets('profile Retry loads current supplier identity', (tester) async {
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
    expect(find.text('Sign out'), findsOneWidget);
    repository.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Test Supplier'), findsOneWidget);
    expect(find.text('supplier-1'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('changed role is not displayed as approved supplier access', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(_Repository()..role = CampusRole.staff));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Supplier access is unavailable. Contact the CampusKart administrator.',
      ),
      findsOneWidget,
    );
    expect(find.text('Server-approved access'), findsNothing);
  });

  testWidgets('sign out is recoverable from the expired-session state', (
    tester,
  ) async {
    var failSignOut = true;
    var calls = 0;
    final repository = _Repository()
      ..failure = const CampusApiException('expired', statusCode: 401);
    await tester.pumpWidget(
      _screen(
        repository,
        signOut: () async {
          calls++;
          if (failSignOut) throw const SocketException('offline');
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Unable to sign out. Please try again.'), findsOneWidget);
    expect(find.byType(SupplierProfileScreen), findsOneWidget);
    expect(find.byType(GetStartedScreen), findsNothing);
    failSignOut = false;
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byType(GetStartedScreen), findsOneWidget);
    expect(find.byType(SupplierProfileScreen), findsNothing);
  });

  for (final entry in {
    401:
        'Your session has expired. Sign out and sign in again to view your supplier profile.',
    403:
        'Supplier access is unavailable. Contact the CampusKart administrator.',
    503:
        'Your supplier profile is temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('supplier profile explains status ${entry.key}', (
      tester,
    ) async {
      final repository = _Repository()
        ..failure = CampusApiException('failed', statusCode: entry.key);
      await tester.pumpWidget(_screen(repository));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
    });
  }
}
