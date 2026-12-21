import 'package:campus_kart/features/payments/data/payment_repository.dart';
import 'package:campus_kart/features/payments/data/razorpay_checkout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const checkout = PaymentCheckout(
    keyId: 'rzp_test_fixture',
    providerOrderId: 'order_fixture',
    amountMinor: 12500,
  );
  const channel = MethodChannel('razorpay_flutter');
  test('live credentials cannot open Android checkout', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(
      () => RazorpayCheckout().open(
        const PaymentCheckout(
          keyId: 'rzp_live_fixture',
          providerOrderId: 'order_fixture',
          amountMinor: 12500,
        ),
      ),
      throwsStateError,
    );
  });
  for (final entry in {
    2: CheckoutFailure.cancelled,
    1: CheckoutFailure.failed,
  }.entries) {
    test(
      'native checkout reports ${entry.value.name} without a receipt',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              channel,
              (call) async => call.method == 'open'
                  ? {
                      'type': 1,
                      'data': {'code': entry.key},
                    }
                  : null,
            );
        await expectLater(
          RazorpayCheckout().open(checkout),
          throwsA(entry.value),
        );
      },
    );
  }
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test('unsupported platforms fail clearly before opening native checkout', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(() => RazorpayCheckout().open(checkout), throwsStateError);
  });
  test(
    'async native plugin failures become a recoverable checkout error',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            throw PlatformException(code: 'fixture-failure');
          });
      await expectLater(
        RazorpayCheckout().open(checkout),
        throwsA(isA<PlatformException>()),
      );
    },
  );
  test(
    'native success returns a receipt for later server verification',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      Map<dynamic, dynamic>? sentOptions;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'open') {
              sentOptions = call.arguments as Map<dynamic, dynamic>;
            }
            return {
              'type': 0,
              'data': {
                'razorpay_payment_id': 'pay_fixture',
                'razorpay_order_id': 'order_fixture',
                'razorpay_signature': 'signed-receipt',
              },
            };
          });
      final receipt = await RazorpayCheckout().open(
        checkout,
        orderReference: 'CK-TEST',
      );
      expect(sentOptions?['description'], 'Order #CK-TEST — test payment');
      expect(receipt.paymentId, 'pay_fixture');
      expect(receipt.signature, 'signed-receipt');
    },
  );
}
