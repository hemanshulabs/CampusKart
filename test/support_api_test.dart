import 'dart:convert';

import 'package:campus_kart/features/orders/data/order_support_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'staff support request sends the selected order and parses saved reference',
    () async {
      final repository = OrderSupportRepository(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/v1/support');
          expect(request.headers['Authorization'], 'Bearer test-token');
          expect(jsonDecode(request.body), {
            'orderId': 'order-1',
            'issueType': 'missing_item',
            'message': 'An item was missing from my order.',
          });
          return http.Response(
            jsonEncode({
              'request': {
                'reference': 'SUP-123',
                'orderId': 'order-1',
                'orderReference': 'CK-123',
                'issueType': 'missing_item',
                'message': 'An item was missing from my order.',
                'status': 'open',
                'createdAt': '2026-10-05T10:00:00Z',
              },
            }),
            201,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final request = await repository.submit(
        'test-token',
        orderId: 'order-1',
        issueType: 'missing_item',
        message: 'An item was missing from my order.',
      );

      expect(request.reference, 'SUP-123');
      expect(request.orderReference, 'CK-123');
      expect(request.status, 'open');
    },
  );

  test('support repository parses the authenticated request list', () async {
    final repository = OrderSupportRepository(
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/support');
        expect(request.headers['Authorization'], 'Bearer test-token');
        return http.Response(
          jsonEncode({
            'requests': [
              {
                'reference': 'SUP-123',
                'orderId': 'order-1',
                'orderReference': 'CK-123',
                'issueType': 'missing_item',
                'message': 'An item was missing from my order.',
                'status': 'open',
                'createdAt': '2026-10-05T10:00:00Z',
              },
            ],
          }),
          200,
        );
      }),
    );

    final requests = await repository.getRequests('test-token');

    expect(requests, hasLength(1));
    expect(requests.single.orderId, 'order-1');
    expect(requests.single.status, 'open');
  });
}
