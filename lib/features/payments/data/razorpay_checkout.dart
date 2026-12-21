import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'payment_repository.dart';

class PaymentReceipt {
  const PaymentReceipt(this.paymentId, this.signature);
  final String paymentId;
  final String signature;
}

enum CheckoutFailure implements Exception {
  cancelled,
  failed,
  incomplete,
  timeout,
}

class RazorpayCheckout {
  Razorpay? _sdk;
  Completer<PaymentReceipt>? _pending;
  Future<PaymentReceipt> open(
    PaymentCheckout checkout, {
    String? orderReference,
  }) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw StateError(
        'CampusKart payment checkout is supported on Android only.',
      );
    }
    if (!RegExp(r'^rzp_test_[A-Za-z0-9]+$').hasMatch(checkout.keyId) ||
        !RegExp(r'^order_[A-Za-z0-9]+$').hasMatch(checkout.providerOrderId) ||
        checkout.amountMinor < 100) {
      throw StateError('Invalid online test checkout.');
    }
    if (_pending != null) throw StateError('Checkout is already open.');
    final pending = _pending = Completer<PaymentReceipt>();
    final sdk = _sdk = Razorpay();
    // Both listener registration (resync) and open are async-void in the SDK.
    runZonedGuarded(
      () {
        sdk.on(Razorpay.EVENT_PAYMENT_SUCCESS, (
          PaymentSuccessResponse receipt,
        ) {
          if (pending.isCompleted) return;
          if (receipt.orderId != checkout.providerOrderId ||
              receipt.paymentId?.isNotEmpty != true ||
              receipt.signature?.isNotEmpty != true) {
            pending.completeError(CheckoutFailure.incomplete);
          } else {
            pending.complete(
              PaymentReceipt(receipt.paymentId!, receipt.signature!),
            );
          }
        });
        sdk.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse failure) {
          if (!pending.isCompleted) {
            pending.completeError(
              failure.code == Razorpay.PAYMENT_CANCELLED
                  ? CheckoutFailure.cancelled
                  : CheckoutFailure.failed,
            );
          }
        });
        sdk.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse wallet) {
          if (!pending.isCompleted) {
            pending.completeError(CheckoutFailure.incomplete);
          }
        });
        sdk.open({
          'key': checkout.keyId,
          'order_id': checkout.providerOrderId,
          'amount': checkout.amountMinor,
          'currency': 'INR',
          'name': 'CampusKart',
          'description':
              orderReference != null && orderReference.trim().isNotEmpty
              ? 'Order #${orderReference.trim()} — test payment'
              : 'College demo — test payment',
        });
      },
      (error, stack) {
        if (!pending.isCompleted) pending.completeError(error);
      },
    );
    return pending.future
        .timeout(
          const Duration(minutes: 5),
          onTimeout: () => throw CheckoutFailure.timeout,
        )
        .whenComplete(() {
          sdk.clear();
          _sdk = null;
          _pending = null;
        });
  }

  void dispose() {
    _sdk?.clear();
    if (_pending?.isCompleted == false) {
      _pending!.completeError(
        StateError('Checkout closed. Refresh payment status.'),
      );
    }
  }
}
