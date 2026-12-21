import 'dart:async';
import 'dart:io';

import 'package:campus_kart/core/admin/campus_reconciliation_payment.dart';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/features/admin/admin_payment_reconciliation_screen.dart';
import 'package:campus_kart/features/admin/data/admin_payment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CampusReconciliationPayment _record(
  String id, {
  String status = 'pending',
  String? reference = 'existing-ref',
  String method = 'pay_at_pickup',
  String orderStatus = 'completed',
}) => CampusReconciliationPayment(
  orderId: id,
  orderReference: 'CK-$id',
  totalMinor: 2500,
  orderStatus: orderStatus,
  status: status,
  reference: reference,
  method: method,
  updatedAt: DateTime(2026),
);

class _Repository extends AdminPaymentRepository {
  Object? loadFailure;
  Object? updateFailure;
  String? filter;
  int updates = 0;
  List<CampusReconciliationPayment> records = [
    _record('first'),
    _record('second', status: 'paid'),
  ];
  Completer<CampusReconciliationPayment>? pending;

  @override
  Future<List<CampusReconciliationPayment>> list(
    String token, {
    String? status,
  }) async {
    expect(token, 'admin-token');
    filter = status;
    if (loadFailure != null) throw loadFailure!;
    return records
        .where((item) => status == null || item.status == status)
        .toList();
  }

  @override
  Future<CampusReconciliationPayment> update(
    String token,
    String orderId, {
    required String status,
    String? reference,
    required String reason,
  }) async {
    expect(token, 'admin-token');
    expect(orderId, 'first');
    expect(reference, 'new-ref');
    expect(reason, 'Settlement checked');
    updates++;
    if (updateFailure != null) throw updateFailure!;
    return pending != null
        ? await pending!.future
        : _record(orderId, status: status, reference: reference);
  }
}

Future<void> _mount(WidgetTester tester, _Repository repository) async {
  await tester.pumpWidget(
    MaterialApp(
      home: AdminPaymentReconciliationScreen(
        repository: repository,
        sessionToken: () async => 'admin-token',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _edit(WidgetTester tester) async {
  await tester.tap(find.text('CK-first'));
  await tester.pumpAndSettle();
  expect(find.text('existing-ref'), findsOneWidget);
  await tester.enterText(
    find.widgetWithText(TextField, 'Settlement/reference'),
    '  new-ref  ',
  );
  await tester.enterText(
    find.widgetWithText(TextField, 'Audit reason'),
    '  Settlement checked  ',
  );
}

void main() {
  testWidgets('online records cannot use the manual reconciliation editor', (
    tester,
  ) async {
    final repository = _Repository()
      ..records = [
        _record(
          'first',
          status: 'paid',
          method: 'razorpay',
          orderStatus: 'cancelled',
        ),
      ];
    await _mount(tester, repository);
    expect(find.textContaining('Refund review required'), findsOneWidget);
    await tester.tap(find.text('CK-first'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Razorpay test payment: use the provider dashboard for refunds, then refresh payment status.',
      ),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(repository.updates, 0);
  });
  testWidgets('offline Retry keeps status selection', (tester) async {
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
    expect(find.text('CK-first'), findsNothing);
    repository.loadFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(repository.filter, 'pending');
    expect(find.text('CK-first'), findsOneWidget);
    expect(find.text('CK-second'), findsNothing);
  });

  testWidgets('failed save keeps edits and later confirmed save succeeds', (
    tester,
  ) async {
    final repository = _Repository()
      ..updateFailure = const SocketException('offline');
    await _mount(tester, repository);
    await _edit(tester);
    await tester.tap(find.text('Save record'));
    await tester.pumpAndSettle();
    expect(find.text('  new-ref  '), findsOneWidget);
    expect(find.text('  Settlement checked  '), findsOneWidget);
    expect(
      find.text(
        'Unable to confirm the payment update. Your edits are retained; reconnect and retry.',
      ),
      findsOneWidget,
    );
    expect(find.text('Payment record updated.'), findsNothing);
    expect(tester.takeException(), isNull);
    repository.updateFailure = null;
    await tester.tap(find.text('Save record'));
    await tester.pumpAndSettle();
    expect(repository.updates, 2);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Payment record updated.'), findsOneWidget);
    expect(find.textContaining('new-ref'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'server-confirmed payment removes record from mismatched filter',
    (tester) async {
      final repository = _Repository();
      await _mount(tester, repository);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
      await tester.pumpAndSettle();
      await _edit(tester);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paid').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save record'));
      await tester.pumpAndSettle();
      expect(repository.updates, 1);
      expect(find.text('CK-first'), findsNothing);
      expect(
        find.text('No payment records match this filter.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'pending save blocks dismissal refresh filters and duplicate saves',
    (tester) async {
      final pending = Completer<CampusReconciliationPayment>();
      final repository = _Repository()..pending = pending;
      await _mount(tester, repository);
      await _edit(tester);
      await tester.tap(find.text('Save record'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
            .onPressed,
        isNull,
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton &&
                    widget.tooltip == 'Refresh payment records',
                skipOffstage: false,
              ),
            )
            .onPressed,
        isNull,
      );
      for (final chip in tester.widgetList<ChoiceChip>(
        find.byType(ChoiceChip, skipOffstage: false),
      )) {
        expect(chip.onSelected, isNull);
      }
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Reconcile CK-first'), findsOneWidget);
      pending.complete(_record('first', reference: 'new-ref'));
      await tester.pumpAndSettle();
      expect(repository.updates, 1);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets('audit reason is required and Cancel makes no update', (
    tester,
  ) async {
    final repository = _Repository();
    await _mount(tester, repository);
    await tester.tap(find.text('CK-first'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save record'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter an audit reason (min 3 characters).'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.updates, 0);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('server rejection releases save and retains reference', (
    tester,
  ) async {
    final repository = _Repository()
      ..updateFailure = const CampusApiException(
        'Refund is not allowed.',
        statusCode: 409,
      );
    await _mount(tester, repository);
    await _edit(tester);
    await tester.tap(find.text('Save record'));
    await tester.pumpAndSettle();
    expect(find.text('Refund is not allowed.'), findsOneWidget);
    expect(find.text('  new-ref  '), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Save record'),
          )
          .onPressed,
      isNotNull,
    );
    expect(find.text('Payment record updated.'), findsNothing);
  });

  testWidgets(
    'late save after screen disposal does not update disposed widgets',
    (tester) async {
      final pending = Completer<CampusReconciliationPayment>();
      final repository = _Repository()..pending = pending;
      await _mount(tester, repository);
      await _edit(tester);
      await tester.tap(find.text('Save record'));
      await tester.pump();
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      pending.complete(_record('first', reference: 'new-ref'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('payment cards and editor fit a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _mount(tester, _Repository());
    expect(tester.takeException(), isNull);
    await _edit(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty ledger has a distinct empty state', (tester) async {
    await _mount(tester, _Repository()..records = []);
    expect(find.text('No payment records match this filter.'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  for (final entry in {
    401: 'Your session has expired. Sign in again to reconcile payments.',
    403:
        'Payment reconciliation access is unavailable. Contact the CampusKart administrator.',
    503:
        'Payment records are temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('payment reconciliation explains status ${entry.key}', (
      tester,
    ) async {
      await _mount(
        tester,
        _Repository()
          ..loadFailure = CampusApiException('failed', statusCode: entry.key),
      );
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text(entry.key == 401 ? 'Sign in' : 'Retry'), findsOneWidget);
      expect(find.text('CK-first'), findsNothing);
    });
  }
}
