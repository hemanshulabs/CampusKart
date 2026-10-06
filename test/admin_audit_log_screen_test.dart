import 'dart:async';
import 'dart:io';

import 'package:campus_kart/core/admin/campus_audit_event.dart';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/features/admin/admin_audit_log_screen.dart';
import 'package:campus_kart/features/admin/data/admin_audit_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CampusAuditEvent _event({
  String action = 'status_changed',
  Object? fields = const {'toStatus': 'active'},
}) => CampusAuditEvent(
  id: 'event-1',
  source: 'access',
  actorClerkUserId: 'demo-admin',
  actorDisplayName: null,
  entityType: 'account',
  entityId: 'demo-staff',
  action: action,
  reason: 'Eligibility verified',
  changedFields: fields,
  createdAt: DateTime(2026, 10, 6, 10),
);

class _Repository extends AdminAuditRepository {
  Object? failure;
  int calls = 0;
  String? lastSource;
  String? lastQuery;
  List<CampusAuditEvent> events = [_event()];
  Completer<List<CampusAuditEvent>>? pending;

  @override
  Future<List<CampusAuditEvent>> search(
    String token, {
    String? source,
    String? query,
  }) async {
    expect(token, 'admin-token');
    calls++;
    lastSource = source;
    lastQuery = query;
    if (failure != null) throw failure!;
    return pending != null ? await pending!.future : events;
  }
}

Future<void> _mount(WidgetTester tester, _Repository repository) async {
  await tester.pumpWidget(
    MaterialApp(
      home: AdminAuditLogScreen(
        repository: repository,
        sessionToken: () async => 'admin-token',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Retry preserves query and source after connection failure', (
    tester,
  ) async {
    final repository = _Repository();
    await _mount(tester, repository);
    await tester.enterText(find.byType(TextField), '  demo-staff  ');
    repository.failure = const SocketException('offline');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Access'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
      ),
      findsOneWidget,
    );
    expect(find.text('Status Changed'), findsNothing);
    repository.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(repository.lastSource, 'access');
    expect(repository.lastQuery, 'demo-staff');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '  demo-staff  ',
    );
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Access'))
          .selected,
      isTrue,
    );
    expect(find.text('Status Changed'), findsOneWidget);
  });

  testWidgets('empty search results do not display a failure', (tester) async {
    await _mount(tester, _Repository()..events = []);
    expect(find.text('No audit events match these filters.'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets(
    'details expose recorded data and tolerate missing fields and action',
    (tester) async {
      final repository = _Repository();
      await _mount(tester, repository);
      await tester.tap(find.text('Status Changed'));
      await tester.pumpAndSettle();
      expect(find.textContaining('demo-staff'), findsOneWidget);
      expect(find.textContaining('Eligibility verified'), findsOneWidget);
      expect(find.textContaining('"toStatus": "active"'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      repository.events = [_event(action: '__', fields: null)];
      await tester.tap(find.byTooltip('Refresh audit log'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Audit event'));
      await tester.pumpAndSettle();
      expect(find.text('{}'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'search matches server length limit and submits through search action',
    (tester) async {
      final repository = _Repository();
      await _mount(tester, repository);
      final oversized = List.filled(81, 'a').join();
      await tester.enterText(find.byType(TextField), oversized);
      expect(
        tester
            .widget<TextField>(find.byType(TextField))
            .controller!
            .text
            .length,
        80,
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(repository.lastQuery, List.filled(80, 'a').join());
      expect(repository.calls, 2);
    },
  );

  testWidgets('multi-unit search characters cannot exceed the API limit', (
    tester,
  ) async {
    final repository = _Repository();
    await _mount(tester, repository);
    await tester.enterText(
      find.byType(TextField),
      List.filled(41, '😀').join(),
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.calls, 1);
    expect(
      find.text('Search text is too long. Shorten it before searching.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('overlapping refresh attempts issue only one request', (
    tester,
  ) async {
    final pending = Completer<List<CampusAuditEvent>>();
    final repository = _Repository();
    await _mount(tester, repository);
    repository.pending = pending;
    await tester.tap(find.byTooltip('Refresh audit log'));
    await tester.tap(find.byTooltip('Refresh audit log'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(repository.calls, 2);
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButton && widget.tooltip == 'Refresh audit log',
            ),
          )
          .onPressed,
      isNull,
    );
    pending.complete([_event()]);
    await tester.pumpAndSettle();
    expect(find.text('Status Changed'), findsOneWidget);
  });

  testWidgets('late response after leaving screen causes no state update', (
    tester,
  ) async {
    final pending = Completer<List<CampusAuditEvent>>();
    final repository = _Repository();
    await _mount(tester, repository);
    repository.pending = pending;
    await tester.tap(find.byTooltip('Refresh audit log'));
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    pending.complete([_event()]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final entry in {
    401: 'Your session has expired. Sign in again to view audit records.',
    403:
        'Audit log access is unavailable. Contact the CampusKart administrator.',
    503:
        'Audit records are temporarily unavailable. Retry when the service is ready.',
  }.entries) {
    testWidgets('audit log explains status ${entry.key}', (tester) async {
      final repository = _Repository()
        ..failure = CampusApiException('failed', statusCode: entry.key);
      await _mount(tester, repository);
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text(entry.key == 401 ? 'Sign in' : 'Retry'), findsOneWidget);
      expect(find.text('Status Changed'), findsNothing);
    });
  }
}
