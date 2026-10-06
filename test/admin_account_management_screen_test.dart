import 'dart:async';
import 'dart:io';

import 'package:campus_kart/core/admin/campus_managed_account.dart';
import 'package:campus_kart/core/auth/campus_account.dart';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/features/admin/admin_account_management_screen.dart';
import 'package:campus_kart/features/admin/data/admin_account_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CampusManagedAccount _account(
  String id,
  String name, {
  String status = 'active',
}) => CampusManagedAccount(
  clerkUserId: id,
  displayName: name,
  contactEmail: id == 'staff' ? 'verified-staff@example.test' : null,
  role: id == 'admin' ? 'administrator' : 'staff',
  status: status,
  updatedAt: DateTime(2026),
);

class _Repository extends AdminAccountRepository {
  Object? loadFailure;
  Object? updateFailure;
  int updates = 0;
  String? lastFilter;
  String? lastReason;
  Completer<CampusManagedAccount>? pending;

  @override
  Future<AdminAccountsSnapshot> load(String token, {String? status}) async {
    expect(token, 'admin-token');
    lastFilter = status;
    if (loadFailure != null) throw loadFailure!;
    return AdminAccountsSnapshot(
      accounts: [
        for (final account in [
          _account('staff', 'Test Staff'),
          _account('admin', 'Test Admin'),
        ])
          if (status == null || status == account.status) account,
      ],
      currentAccount: const CampusAccount(
        clerkUserId: 'admin',
        role: CampusRole.administrator,
        status: 'active',
      ),
    );
  }

  @override
  Future<CampusManagedAccount> update(
    String token,
    String clerkUserId, {
    required String role,
    required String status,
    required String reason,
    String? supplierId,
  }) async {
    expect(token, 'admin-token');
    expect(clerkUserId, 'staff');
    updates++;
    lastReason = reason;
    if (updateFailure != null) throw updateFailure!;
    return pending != null
        ? await pending!.future
        : _account('staff', 'Test Staff', status: status);
  }
}

Future<void> _mount(WidgetTester tester, _Repository repository) async {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: AdminAccountManagementScreen(
        repository: repository,
        sessionToken: () async => 'admin-token',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _edit(WidgetTester tester) async {
  await tester.tap(find.text('Test Staff'));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.widgetWithText(TextField, 'Reason'),
    'Roster checked',
  );
}

Future<void> _save(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Save audited change');
  await tester.ensureVisible(button);
  await tester.tap(button);
}

void main() {
  testWidgets('administrator can find applicants by verified email', (
    tester,
  ) async {
    await _mount(tester, _Repository());
    expect(find.textContaining('verified-staff@example.test'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      'verified-staff@example.test',
    );
    await tester.pumpAndSettle();
    expect(find.text('Test Staff'), findsOneWidget);
    expect(find.text('Test Admin'), findsNothing);
  });
  testWidgets('offline Retry preserves search and selected status', (
    tester,
  ) async {
    final repository = _Repository();
    await _mount(tester, repository);
    await tester.enterText(find.byType(TextField), 'Staff');
    repository.loadFailure = const SocketException('offline');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Active'));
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
    expect(repository.lastFilter, 'active');
    expect(find.text('Test Staff'), findsOneWidget);
    expect(find.text('Test Admin'), findsNothing);
    expect(find.text('Staff'), findsOneWidget);
  });

  testWidgets('failed save retains reason and permits retry', (tester) async {
    final repository = _Repository()
      ..updateFailure = const SocketException('offline');
    await _mount(tester, repository);
    await _edit(tester);
    await _save(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Roster checked'), findsOneWidget);
    expect(
      find.text(
        'Unable to confirm the account update. Your edits are retained; reconnect and retry.',
      ),
      findsOneWidget,
    );
    repository.updateFailure = null;
    await _save(tester);
    await tester.pumpAndSettle();
    expect(repository.updates, 2);
    expect(repository.lastReason, 'Roster checked');
    expect(find.text('Update Test Staff'), findsNothing);
    expect(find.text('Account access updated.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending save blocks cancel refresh and repeated saves', (
    tester,
  ) async {
    final pending = Completer<CampusManagedAccount>();
    final repository = _Repository()..pending = pending;
    await _mount(tester, repository);
    await _edit(tester);
    await _save(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButton && widget.tooltip == 'Refresh accounts',
              skipOffstage: false,
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Update Test Staff'), findsOneWidget);
    pending.complete(_account('staff', 'Test Staff'));
    await tester.pumpAndSettle();
    expect(repository.updates, 1);
    expect(find.text('Update Test Staff'), findsNothing);
  });

  testWidgets('confirmed status change removes account from active filter', (
    tester,
  ) async {
    final repository = _Repository();
    await _mount(tester, repository);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Active'));
    await tester.pumpAndSettle();
    await _edit(tester);
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suspended').last);
    await tester.pumpAndSettle();
    await _save(tester);
    await tester.pumpAndSettle();
    expect(find.text('Test Staff'), findsNothing);
    expect(find.text('Test Admin'), findsOneWidget);
  });

  testWidgets('self change is blocked and Cancel makes no update', (
    tester,
  ) async {
    final repository = _Repository();
    await _mount(tester, repository);
    await tester.tap(find.text('Test Admin'));
    await tester.pumpAndSettle();
    expect(
      find.text('Administrators cannot change their own role or status.'),
      findsOneWidget,
    );
    await _edit(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.updates, 0);
    expect(find.text('Update Test Staff'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final entry in {
    401: 'Your session has expired. Sign in again to manage accounts.',
    403:
        'Account management access is unavailable. Contact the CampusKart administrator.',
    503:
        'Account management is temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('account management explains status ${entry.key}', (
      tester,
    ) async {
      await _mount(
        tester,
        _Repository()
          ..loadFailure = CampusApiException('failed', statusCode: entry.key),
      );
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text(entry.key == 401 ? 'Sign in' : 'Retry'), findsOneWidget);
      expect(find.text('Test Staff'), findsNothing);
    });
  }
}
