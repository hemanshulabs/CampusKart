import 'dart:convert';
import 'package:campus_kart/features/admin/admin_support_screen.dart';
import 'package:campus_kart/features/admin/data/admin_support_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Widget screen(MockClient client) => MaterialApp(
  home: AdminSupportScreen(
    repository: AdminSupportRepository(client: client),
    sessionToken: () async => 'fixture',
  ),
);

void main() {
  testWidgets('administrator can retry a failed load and see an empty inbox', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      screen(
        MockClient((request) async {
          if (calls++ == 0) return http.Response('unavailable', 503);
          return http.Response('{"requests":[]}', 200);
        }),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No support requests yet.'), findsOneWidget);
  });

  testWidgets(
    'administrator reviews a complaint and can retry a resolution without losing the draft',
    (tester) async {
      final row = {
        'reference': 'SUP-001',
        'orderId': '1',
        'orderReference': 'CK-1',
        'issueType': 'missing_item',
        'message': 'One item was missing.',
        'createdAt': '2026-12-18T12:00:00Z',
        'status': 'open',
      };
      var saves = 0;
      await tester.pumpWidget(
        screen(
          MockClient((request) async {
            expect(request.headers['Authorization'], 'Bearer fixture');
            if (request.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'requests': [row],
                }),
                200,
              );
            }
            expect(request.method, 'PATCH');
            expect(
              request.url.path,
              endsWith('/admin/support/SUP-001/resolve'),
            );
            expect(jsonDecode(request.body), {
              'resolution': 'Replaced the item.',
            });
            if (++saves == 1) {
              return http.Response('{"error":"Please retry."}', 503);
            }
            return http.Response(
              jsonEncode({
                'request': {
                  ...row,
                  'status': 'resolved',
                  'resolution': 'Replaced the item.',
                },
              }),
              200,
            );
          }),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('SUP-001'));
      await tester.pumpAndSettle();
      expect(find.text('One item was missing.'), findsOneWidget);
      await tester.tap(find.text('Resolve request'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark resolved'));
      await tester.pumpAndSettle();
      expect(saves, 0);
      await tester.enterText(find.byType(TextField), 'Replaced the item.');
      await tester.tap(find.text('Mark resolved'));
      await tester.pumpAndSettle();
      expect(find.text('Please retry.'), findsOneWidget);
      expect(find.text('Replaced the item.'), findsOneWidget);
      await tester.tap(find.text('Mark resolved'));
      await tester.pumpAndSettle();
      expect(saves, 2);
      expect(find.text('Resolution: Replaced the item.'), findsOneWidget);
      expect(find.text('Resolve request'), findsNothing);
    },
  );
}
