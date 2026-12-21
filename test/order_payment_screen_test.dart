import 'dart:async';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/payments/data/payment_repository.dart';
import 'package:campus_kart/features/payments/data/razorpay_checkout.dart';
import 'package:campus_kart/features/payments/order_payment_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final order = CampusOrder(
  id: 'campus-order',
  orderReference: 'CK-TEST',
  status: 'placed',
  pickupLocation: 'Counter',
  pickupWindow: 'Tomorrow',
  totalMinor: 12500,
  createdAt: DateTime.utc(2026),
);

class FakeRepository extends PaymentRepository {
  OrderPayment payment = const OrderPayment(
    method: 'pay_at_pickup',
    status: 'pending',
    onlineEnabled: true,
    totalMinor: 12500,
  );
  Object? loadError;
  Object? verifyError;
  int checkouts = 0;
  int syncs = 0;
  int verifications = 0;
  @override
  Future<OrderPayment> get(String token, String id) async {
    if (loadError != null) throw loadError!;
    return payment;
  }

  @override
  Future<OrderPayment> sync(String token, String id) async {
    syncs++;
    return payment;
  }

  @override
  Future<PaymentCheckout> checkout(String token, String id) async {
    checkouts++;
    return const PaymentCheckout(
      keyId: 'rzp_test_fixture',
      providerOrderId: 'order_fixture',
      amountMinor: 12500,
    );
  }

  @override
  Future<OrderPayment> verify(
    String token,
    String id,
    String paymentId,
    String signature,
  ) async {
    verifications++;
    if (verifyError != null) throw verifyError!;
    return payment = const OrderPayment(
      method: 'razorpay',
      status: 'paid',
      onlineEnabled: true,
      totalMinor: 12500,
    );
  }
}

class FakeGateway extends RazorpayCheckout {
  Completer<PaymentReceipt>? receipt;
  String? lastOrderReference;
  @override
  Future<PaymentReceipt> open(
    PaymentCheckout checkout, {
    String? orderReference,
  }) async {
    lastOrderReference = orderReference;
    return receipt == null
        ? const PaymentReceipt('pay_fixture', 'signature')
        : receipt!.future;
  }

  @override
  void dispose() {}
}

Widget screen(FakeRepository repository, FakeGateway gateway) => MaterialApp(
  home: OrderPaymentScreen(
    order: order,
    repository: repository,
    gateway: gateway,
    sessionToken: () async => 'staff-token',
  ),
);

void main() {
  testWidgets(
    'partial collection shows the verified balance and updated total',
    (tester) async {
      final repository = FakeRepository()
        ..payment = const OrderPayment(
          method: 'pay_at_pickup',
          status: 'pending',
          orderStatus: 'ready',
          onlineEnabled: false,
          providerConfigured: true,
          totalMinor: 8500,
          collectedMinor: 6000,
        );
      await tester.pumpWidget(screen(repository, FakeGateway()));
      await tester.pumpAndSettle();
      expect(find.text('\u20b985.00'), findsOneWidget);
      expect(find.textContaining('\u20b925.00 remaining'), findsOneWidget);
      expect(find.text(order.formattedTotal), findsNothing);
      expect(find.textContaining('Pay online'), findsNothing);
    },
  );
  testWidgets('started fulfillment does not imply missing test credentials', (
    tester,
  ) async {
    final repository = FakeRepository()
      ..payment = const OrderPayment(
        method: 'pay_at_pickup',
        orderStatus: 'placed',
        status: 'pending',
        onlineEnabled: false,
        providerConfigured: true,
        totalMinor: 12500,
      );
    await tester.pumpWidget(screen(repository, FakeGateway()));
    await tester.pumpAndSettle();
    expect(find.textContaining('not configured'), findsNothing);
    expect(find.textContaining('Pay online'), findsNothing);
    expect(find.text('Pay at pickup.'), findsOneWidget);
  });
  testWidgets('rejected orders never prompt collection', (tester) async {
    final repository = FakeRepository()
      ..payment = const OrderPayment(
        method: 'pay_at_pickup',
        orderStatus: 'rejected',
        status: 'pending',
        onlineEnabled: false,
        providerConfigured: true,
        totalMinor: 0,
      );
    await tester.pumpWidget(screen(repository, FakeGateway()));
    await tester.pumpAndSettle();
    expect(find.textContaining('No payment is due'), findsOneWidget);
    expect(find.text('Pay at pickup.'), findsNothing);
  });

  testWidgets('a cancelled checkout requires refresh before retry', (
    tester,
  ) async {
    final repository = FakeRepository();
    final gateway = FakeGateway()..receipt = Completer<PaymentReceipt>();
    await tester.pumpWidget(screen(repository, gateway));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pay online — test mode'));
    await tester.pump();
    gateway.receipt!.completeError(CheckoutFailure.cancelled);
    await tester.pumpAndSettle();
    expect(find.textContaining('Checkout cancelled.'), findsOneWidget);
    expect(repository.verifications, 0);
    expect(find.text('Pay online — test mode'), findsNothing);
    repository.payment = const OrderPayment(
      method: 'razorpay',
      status: 'failed',
      onlineEnabled: true,
      totalMinor: 12500,
    );
    await tester.tap(find.text('Refresh payment status'));
    await tester.pumpAndSettle();
    expect(find.text('Payment status: FAILED'), findsOneWidget);
    expect(find.text('Pay online — test mode'), findsOneWidget);
  });

  testWidgets('late capture and cancelled-order refund follow server state', (
    tester,
  ) async {
    final repository = FakeRepository();
    OrderPayment state(String status, {bool waiting = false}) =>
        OrderPayment.fromJson({
          'method': 'razorpay',
          'orderStatus': waiting ? 'placed' : 'cancelled',
          'status': status,
          'onlineEnabled': true,
          'totalMinor': 12500,
          'awaitingCapture': waiting,
        });
    repository.payment = state('pending', waiting: true);
    await tester.pumpWidget(screen(repository, FakeGateway()));
    await tester.pumpAndSettle();
    expect(find.text('Payment status: PROCESSING'), findsOneWidget);
    expect(find.text('Pay online — test mode'), findsNothing);
    for (final status in ['paid', 'refunded']) {
      repository.payment = state(status);
      await tester.tap(find.text('Refresh payment status'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          status == 'paid' ? 'refund review' : 'Full refund confirmed',
        ),
        findsOneWidget,
      );
      expect(find.text('Pay online — test mode'), findsNothing);
    }
    expect(repository.checkouts, 0);
  });
  testWidgets('expired payment session offers sign-in recovery', (
    tester,
  ) async {
    final repository = FakeRepository()
      ..loadError = const CampusApiException(
        'Your session has expired.',
        statusCode: 401,
      );
    await tester.pumpWidget(screen(repository, FakeGateway()));
    await tester.pumpAndSettle();
    expect(find.text('Sign in again'), findsOneWidget);
    expect(find.text('Pay online — test mode'), findsNothing);
  });
  testWidgets('unconfigured integration preserves pickup and offers refresh', (
    tester,
  ) async {
    final repository = FakeRepository()
      ..payment = const OrderPayment(
        method: 'pay_at_pickup',
        status: 'pending',
        onlineEnabled: false,
        totalMinor: 12500,
      );
    await tester.pumpWidget(screen(repository, FakeGateway()));
    await tester.pumpAndSettle();
    expect(
      find.text('Online test payments are not configured yet.'),
      findsOneWidget,
    );
    expect(find.text('Pay online — test mode'), findsNothing);
    expect(find.text('Refresh payment status'), findsOneWidget);
  });
  testWidgets('server verification, not SDK receipt, marks the payment paid', (
    tester,
  ) async {
    final repository = FakeRepository();
    final gateway = FakeGateway()..receipt = Completer<PaymentReceipt>();
    await tester.pumpWidget(screen(repository, gateway));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pay online — test mode'));
    await tester.pump();
    expect(find.text('Payment status: PENDING'), findsOneWidget);
    expect(repository.verifications, 0);
    await tester.tap(find.text('Pay online — test mode'));
    expect(repository.checkouts, 1);
    gateway.receipt!.complete(const PaymentReceipt('pay_fixture', 'signature'));
    await tester.pumpAndSettle();
    expect(repository.verifications, 1);
    expect(find.text('Payment status: PAID'), findsOneWidget);
    expect(find.text('Pay online — test mode'), findsNothing);
  });
  testWidgets(
    'failed verification preserves pending state and allows recovery',
    (tester) async {
      final repository = FakeRepository()
        ..verifyError = const CampusApiException(
          'Payment is not captured yet.',
          statusCode: 409,
        );
      await tester.pumpWidget(screen(repository, FakeGateway()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pay online — test mode'));
      await tester.pumpAndSettle();
      expect(find.text('Payment status: PENDING'), findsOneWidget);
      expect(find.text('Payment is not captured yet.'), findsOneWidget);
      repository.payment = const OrderPayment(
        method: 'razorpay',
        status: 'paid',
        onlineEnabled: true,
        totalMinor: 12500,
      );
      await tester.tap(find.text('Refresh payment status'));
      await tester.pumpAndSettle();
      expect(find.text('Payment status: PAID'), findsOneWidget);
    },
  );
  testWidgets('retry after service failure and 320px layout are usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakeRepository()
      ..loadError = const CampusApiException(
        'Payment service unavailable.',
        statusCode: 503,
      );
    await tester.pumpWidget(screen(repository, FakeGateway()));
    await tester.pumpAndSettle();
    expect(find.text('Payment service unavailable.'), findsOneWidget);
    repository.loadError = null;
    await tester.tap(find.text('Refresh payment status'));
    await tester.pumpAndSettle();
    expect(find.text('Payment status: PENDING'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'sync still runs after fulfillment starts when provider is configured',
    (tester) async {
      final repository = FakeRepository()
        ..payment = OrderPayment.fromJson({
          'method': 'razorpay',
          'orderStatus': 'cancelled',
          'status': 'paid',
          'onlineEnabled': false,
          'providerConfigured': true,
          'totalMinor': 12500,
        });
      await tester.pumpWidget(screen(repository, FakeGateway()));
      await tester.pumpAndSettle();

      expect(repository.syncs, 1);
      expect(find.text('Payment status: PAID'), findsOneWidget);
      expect(find.text('Pay online — test mode'), findsNothing);
    },
  );
}
