import 'dart:convert';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/features/payments/data/payment_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'checkout and verification use server amount and a signed receipt',
    () async {
      final client = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer staff-token');
        expect(request.method, 'POST');
        if (request.url.path.endsWith('/payments/ck-1/checkout')) {
          expect(jsonDecode(request.body), isEmpty);
          return http.Response(
            jsonEncode({
              'checkout': {
                'amountMinor': 12500,
                'currency': 'INR',
                'keyId': 'rzp_test_fixture',
                'providerOrderId': 'order_fixture',
              },
            }),
            200,
          );
        }
        expect(request.url.path, endsWith('/payments/ck-1/verify'));
        expect(jsonDecode(request.body), {
          'paymentId': 'pay_fixture',
          'signature': 'fixture-signature',
        });
        return http.Response(
          jsonEncode({
            'payment': {
              'status': 'paid',
              'method': 'razorpay',
              'orderStatus': 'placed',
              'totalMinor': 12500,
              'onlineEnabled': true,
            },
          }),
          200,
        );
      });
      final repository = PaymentRepository(client: client);
      expect(
        (await repository.checkout('staff-token', 'ck-1')).amountMinor,
        12500,
      );
      expect(
        (await repository.verify(
          'staff-token',
          'ck-1',
          'pay_fixture',
          'fixture-signature',
        )).status,
        'paid',
      );
    },
  );

  test(
    'unsupported checkout currency, live key, or fractional minor amount is rejected',
    () {
      for (final change in [
        {'currency': 'USD'},
        {'amountMinor': 100.5},
        {'amountMinor': 99},
        {'keyId': 'rzp_live_notallowed'},
        {'providerOrderId': 'invalid'},
      ]) {
        expect(
          () => PaymentCheckout.fromJson({
            'keyId': 'rzp_test_fixture',
            'providerOrderId': 'order_fixture',
            'amountMinor': 12500,
            'currency': 'INR',
            ...change,
          }),
          throwsA(isA<CampusApiException>()),
        );
      }
    },
  );

  test(
    'providerConfigured defaults to onlineEnabled and preserves explicit true',
    () {
      final legacy = OrderPayment.fromJson({
        'method': 'razorpay',
        'status': 'paid',
        'onlineEnabled': false,
        'totalMinor': 12500,
      });
      expect(legacy.providerConfigured, isFalse);

      final modern = OrderPayment.fromJson({
        'method': 'razorpay',
        'status': 'paid',
        'onlineEnabled': false,
        'providerConfigured': true,
        'totalMinor': 12500,
      });
      expect(modern.onlineEnabled, isFalse);
      expect(modern.providerConfigured, isTrue);
    },
  );

  test('empty session error retains its HTTP status', () async {
    final repository = PaymentRepository(
      client: MockClient((_) async => http.Response('', 401)),
    );
    await expectLater(
      repository.get('expired', 'ck-1'),
      throwsA(
        isA<CampusApiException>().having(
          (e) => e.statusCode,
          'statusCode',
          401,
        ),
      ),
    );
  });
}
