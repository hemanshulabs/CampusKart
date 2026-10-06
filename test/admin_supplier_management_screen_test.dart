import 'dart:async';
import 'dart:io';

import 'package:campus_kart/core/admin/campus_supplier_organization.dart';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/features/admin/admin_supplier_management_screen.dart';
import 'package:campus_kart/features/admin/data/admin_supplier_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CampusSupplierOrganization _supplier(
  String id,
  String name, {
  String status = 'pending',
}) => CampusSupplierOrganization(
  id: id,
  name: name,
  status: status,
  memberCount: 1,
  updatedAt: DateTime(2026),
);

class _Repository extends AdminSupplierRepository {
  Object? loadFailure;
  Object? registrationFailure;
  Object? updateFailure;
  int registrations = 0;
  int updates = 0;
  String? filter;
  Completer<CampusSupplierOrganization>? pendingRegistration;
  Completer<CampusSupplierOrganization>? pendingUpdate;

  @override
  Future<List<CampusSupplierOrganization>> list(
    String token, {
    String? status,
  }) async {
    expect(token, 'admin-token');
    filter = status;
    if (loadFailure != null) throw loadFailure!;
    return [
      for (final item in [
        _supplier('first', 'Test Supplier'),
        _supplier('second', 'Other Supplier', status: 'active'),
      ])
        if (status == null || item.status == status) item,
    ];
  }

  @override
  Future<CampusSupplierOrganization> register(
    String token, {
    required String name,
    required String contactName,
    required String contactEmail,
    required String reason,
  }) async {
    expect(token, 'admin-token');
    expect(name, 'New Supplier');
    expect(contactName, 'Demo Contact');
    expect(contactEmail, 'demo@example.test');
    expect(reason, 'Contact verified');
    registrations++;
    if (registrationFailure != null) throw registrationFailure!;
    return pendingRegistration != null
        ? await pendingRegistration!.future
        : _supplier('new', name);
  }

  @override
  Future<CampusSupplierOrganization> setStatus(
    String token,
    String id, {
    required String status,
    required String reason,
  }) async {
    expect(token, 'admin-token');
    expect(id, 'first');
    expect(status, 'active');
    expect(reason, 'Contact verified');
    updates++;
    if (updateFailure != null) throw updateFailure!;
    return pendingUpdate != null
        ? await pendingUpdate!.future
        : _supplier(id, 'Test Supplier', status: status);
  }
}

Future<void> _mount(WidgetTester tester, _Repository repository) async {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: AdminSupplierManagementScreen(
        repository: repository,
        sessionToken: () async => 'admin-token',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _registration(WidgetTester tester) async {
  await tester.tap(find.text('Register supplier'));
  await tester.pumpAndSettle();
  for (final entry in {
    'Organization name': 'New Supplier',
    'Approved contact name': 'Demo Contact',
    'Approved contact email': 'demo@example.test',
    'Verification reason': 'Contact verified',
  }.entries) {
    await tester.enterText(
      find.widgetWithText(TextField, entry.key),
      entry.value,
    );
  }
}

Future<void> _approval(WidgetTester tester) async {
  await tester.tap(find.text('Approve organization'));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.widgetWithText(TextField, 'Audit reason'),
    'Contact verified',
  );
}

Finder get _confirm => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.widgetWithText(FilledButton, 'Active'),
);

void main() {
  testWidgets('offline Retry retains filter and disables registration', (
    tester,
  ) async {
    final repository = _Repository();
    await _mount(tester, repository);
    repository.loadFailure = const SocketException('offline');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FloatingActionButton>(find.byType(FloatingActionButton))
          .onPressed,
      isNull,
    );
    repository.loadFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(repository.filter, 'pending');
    expect(find.text('Test Supplier'), findsOneWidget);
    expect(find.text('Other Supplier'), findsNothing);
  });

  testWidgets('failed registration preserves draft and releases save', (
    tester,
  ) async {
    final repository = _Repository()
      ..registrationFailure = const SocketException('offline');
    await _mount(tester, repository);
    await _registration(tester);
    await tester.tap(find.text('Register pending supplier'));
    await tester.pumpAndSettle();
    expect(find.text('New Supplier'), findsOneWidget);
    expect(find.text('Contact verified'), findsOneWidget);
    expect(
      find.text('Supplier organization registered for review.'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    repository.registrationFailure = null;
    await tester.tap(find.text('Register pending supplier'));
    await tester.pumpAndSettle();
    expect(repository.registrations, 2);
    expect(find.text('Register supplier organization'), findsNothing);
    expect(find.text('New Supplier'), findsOneWidget);
    expect(
      find.text('Supplier organization registered for review.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'failed approval retains reason and removes item only on confirmed success',
    (tester) async {
      final repository = _Repository()
        ..updateFailure = const SocketException('offline');
      await _mount(tester, repository);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
      await tester.pumpAndSettle();
      await _approval(tester);
      await tester.tap(_confirm);
      await tester.pumpAndSettle();
      expect(find.text('Contact verified'), findsOneWidget);
      expect(find.text('Test Supplier'), findsOneWidget);
      expect(
        find.text(
          'Unable to confirm the supplier update. Your reason is retained; reconnect and retry.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      repository.updateFailure = null;
      await tester.tap(_confirm);
      await tester.pumpAndSettle();
      expect(repository.updates, 2);
      expect(find.text('Test Supplier'), findsNothing);
      expect(find.text('No supplier organizations found.'), findsOneWidget);
      expect(find.text('Supplier active.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'pending approval blocks cancellation refresh and other actions',
    (tester) async {
      final pending = Completer<CampusSupplierOrganization>();
      final repository = _Repository()..pendingUpdate = pending;
      await _mount(tester, repository);
      await _approval(tester);
      await tester.tap(_confirm);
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
                    widget is IconButton &&
                    widget.tooltip == 'Refresh suppliers',
                skipOffstage: false,
              ),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<FloatingActionButton>(
              find.byType(FloatingActionButton, skipOffstage: false),
            )
            .onPressed,
        isNull,
      );
      for (final button in tester.widgetList<FilledButton>(
        find.byType(FilledButton, skipOffstage: false),
      )) {
        expect(button.onPressed, isNull);
      }
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Active Test Supplier?'), findsOneWidget);
      pending.complete(_supplier('first', 'Test Supplier', status: 'active'));
      await tester.pumpAndSettle();
      expect(repository.updates, 1);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets('pending registration blocks closing and duplicate submission', (
    tester,
  ) async {
    final pending = Completer<CampusSupplierOrganization>();
    final repository = _Repository()..pendingRegistration = pending;
    await _mount(tester, repository);
    await _registration(tester);
    await tester.tap(find.text('Register pending supplier'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Register supplier organization'), findsOneWidget);
    pending.complete(_supplier('new', 'New Supplier'));
    await tester.pumpAndSettle();
    expect(repository.registrations, 1);
    expect(find.text('Register supplier organization'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'empty reasons send no requests and cancellation releases controls',
    (tester) async {
      final repository = _Repository();
      await _mount(tester, repository);
      await tester.tap(find.text('Approve organization'));
      await tester.pumpAndSettle();
      await tester.tap(_confirm);
      await tester.pumpAndSettle();
      expect(find.text('Enter an audit reason.'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Register supplier'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Register pending supplier'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter an organization name and verification reason.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repository.updates, 0);
      expect(repository.registrations, 0);
      expect(
        tester
            .widget<FloatingActionButton>(find.byType(FloatingActionButton))
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final entry in {
    401: 'Your session has expired. Sign in again to manage suppliers.',
    403:
        'Supplier management access is unavailable. Contact the CampusKart administrator.',
    503:
        'Supplier approvals are temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('supplier approvals explains status ${entry.key}', (
      tester,
    ) async {
      await _mount(
        tester,
        _Repository()
          ..loadFailure = CampusApiException('failed', statusCode: entry.key),
      );
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text(entry.key == 401 ? 'Sign in' : 'Retry'), findsOneWidget);
      expect(find.text('Test Supplier'), findsNothing);
    });
  }
}
