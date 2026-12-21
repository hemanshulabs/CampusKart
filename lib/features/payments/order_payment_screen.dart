import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/auth/clerk_context.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import '../../core/widgets/kart_ui.dart';
import '../auth/sign_in_screen.dart';
import 'data/payment_repository.dart';
import 'data/razorpay_checkout.dart';

class OrderPaymentScreen extends StatefulWidget {
  const OrderPaymentScreen({
    super.key,
    required this.order,
    this.repository,
    this.gateway,
    this.sessionToken,
  });
  final CampusOrder order;
  final PaymentRepository? repository;
  final RazorpayCheckout? gateway;
  final Future<String> Function()? sessionToken;

  @override
  State<OrderPaymentScreen> createState() => _OrderPaymentScreenState();
}

class _OrderPaymentScreenState extends State<OrderPaymentScreen> {
  late final _repository = widget.repository ?? PaymentRepository();
  late final _gateway = widget.gateway ?? RazorpayCheckout();
  OrderPayment? _payment;
  String? _error;
  bool _busy = false;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _gateway.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    if (widget.sessionToken != null) return widget.sessionToken!();
    final auth = clerkAuthOrNull(context);
    if (auth == null) throw StateError('Please sign in again.');
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _expired = false;
    });
    try {
      final token = await _token();
      var payment = await _repository.get(token, widget.order.id);
      if (payment.method == 'razorpay' &&
          payment.status != 'refunded' &&
          payment.providerConfigured) {
        if (!mounted) return;
        setState(() => _payment = payment);
        payment = await _repository.sync(token, widget.order.id);
      }
      if (mounted) setState(() => _payment = payment);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = _message(error);
          _expired = error is CampusApiException && error.statusCode == 401;
          if (error is CampusApiException &&
              [401, 403, 404].contains(error.statusCode)) {
            _payment = null;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pay() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final checkout = await _repository.checkout(
        await _token(),
        widget.order.id,
      );
      if (!mounted) return;
      if (checkout.amountMinor != widget.order.totalMinor ||
          checkout.amountMinor != _payment?.totalMinor) {
        throw const CampusApiException(
          'The order amount changed. Reopen order details before paying.',
        );
      }
      final receipt = await _gateway.open(
        checkout,
        orderReference: widget.order.orderReference,
      );
      if (!mounted) return;
      final payment = await _repository.verify(
        await _token(),
        widget.order.id,
        receipt.paymentId,
        receipt.signature,
      );
      if (mounted) setState(() => _payment = payment);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = _message(error);
          _expired = error is CampusApiException && error.statusCode == 401;
          if (error is CampusApiException &&
              [401, 403, 404].contains(error.statusCode)) {
            _payment = null;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(Object error) => switch (error) {
    CampusApiException() => error.message,
    CheckoutFailure.cancelled =>
      'Checkout cancelled. Your order is saved. Refresh payment status before retrying.',
    CheckoutFailure.failed =>
      'Checkout failed. Refresh payment status before retrying.',
    CheckoutFailure.timeout =>
      'Checkout timed out. Refresh payment status before retrying.',
    _ =>
      'Checkout could not be confirmed. Your order is saved. Refresh payment status before retrying.',
  };

  String _amount(int minor) => '₹${(minor / 100).toStringAsFixed(2)}';

  String _guidance(OrderPayment payment, String orderStatus, bool payable) {
    if (payment.status == 'refunded') {
      return 'Full refund confirmed. No further payment is needed.';
    }
    if (payment.status == 'paid') {
      return orderStatus == 'cancelled'
          ? 'This cancelled order was paid. Contact support for refund review.'
          : 'Payment confirmed. Do not pay again at pickup.';
    }
    if (payment.awaitingCapture) {
      return 'Waiting for payment confirmation. Refresh shortly and do not pay again.';
    }
    if (orderStatus == 'cancelled') {
      return 'Order cancelled. Do not make another payment.';
    }
    if (orderStatus == 'rejected') {
      return 'Order declined. No payment is due.';
    }
    if (_error != null) return 'Check payment status before paying again.';
    if (payment.method == 'razorpay') {
      return payment.status == 'failed'
          ? 'The last online attempt failed. Do not pay at pickup.'
          : 'Online payment selected. Do not pay again at pickup.';
    }
    if (payment.collectedMinor > 0) {
      final balance = payment.totalMinor - payment.collectedMinor;
      if (balance <= 0) {
        return 'Collection recorded. Refresh before paying again.';
      }
      return '${_amount(payment.collectedMinor)} collected. ${_amount(balance)} remaining at pickup.';
    }
    if (payment.totalMinor == 0) return 'No payment is due.';
    return payable
        ? 'Pay at pickup, or choose an online test payment below.'
        : 'Pay at pickup.';
  }

  KartTone _toneForStatus(OrderPayment payment) {
    if (payment.awaitingCapture) return KartTone.warning;
    return switch (payment.status) {
      'paid' => KartTone.success,
      'refunded' => KartTone.warning,
      'failed' => KartTone.danger,
      _ => KartTone.neutral,
    };
  }

  Future<void> _signIn() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final auth = clerkAuthOrNull(context);
      if (auth != null) await auth.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const SignInScreen()),
        (route) => false,
      );
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to sign out. Please retry.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final payment = _payment;
    final orderStatus = payment?.orderStatus ?? widget.order.status;
    final payable =
        payment != null &&
        _error == null &&
        payment.onlineEnabled &&
        payment.providerConfigured &&
        payment.collectedMinor == 0 &&
        payment.totalMinor == widget.order.totalMinor &&
        ['pending', 'failed'].contains(payment.status) &&
        !payment.awaitingCapture &&
        payment.totalMinor >= 100 &&
        orderStatus == 'placed';
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: KartColors.canvas,
        appBar: AppBar(title: const Text('Order payment')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            KartCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: KartColors.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.payments_outlined,
                      size: 24,
                      color: KartColors.primaryDark,
                      semanticLabel: 'Order payment',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Order #${widget.order.orderReference}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: KartColors.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    payment == null
                        ? widget.order.formattedTotal
                        : _amount(payment.totalMinor),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: KartColors.ink,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (payment != null) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(height: 1, thickness: 0.75),
                    ),
                    KartStatusBadge(
                      label: payment.awaitingCapture
                          ? 'Payment status: PROCESSING'
                          : 'Payment status: ${payment.status.toUpperCase()}',
                      tone: _toneForStatus(payment),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _guidance(payment, orderStatus, payable),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: KartColors.inkSoft,
                      ),
                    ),
                    if (!payment.providerConfigured &&
                        orderStatus == 'placed' &&
                        ['pending', 'failed'].contains(payment.status)) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Online test payments are not configured yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: KartColors.muted,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            if (_busy) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(
                minHeight: 3,
                semanticsLabel: 'Confirming payment',
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              KartBanner(message: _error!, tone: KartTone.danger),
            ],
            const SizedBox(height: 20),
            if (_expired) ...[
              FilledButton.icon(
                onPressed: _busy ? null : _signIn,
                icon: const Icon(Icons.login_rounded, size: 18),
                label: const Text('Sign in again'),
              ),
              const SizedBox(height: 10),
            ],
            if (payable) ...[
              FilledButton.icon(
                onPressed: _busy ? null : _pay,
                icon: const Icon(Icons.lock_outline_rounded, size: 18),
                label: const Text('Pay online — test mode'),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton.icon(
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Refresh payment status'),
            ),
            const SizedBox(height: 16),
            const Text(
              'Test mode only • No real money is charged.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: KartColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
