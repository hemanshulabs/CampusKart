import 'package:flutter/material.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/auth/clerk_context.dart';
import '../../core/orders/campus_order.dart';
import 'data/payment_repository.dart';
import 'data/razorpay_checkout.dart';
import '../auth/sign_in_screen.dart';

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
          payment.onlineEnabled) {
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
      final receipt = await _gateway.open(checkout);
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
      return 'Waiting for Razorpay confirmation. Refresh shortly. Do not pay again.';
    }
    if (orderStatus == 'rejected') return 'Order rejected. No payment is due.';
    if (payment.collectedMinor > 0 &&
        payment.method == 'pay_at_pickup' &&
        orderStatus != 'cancelled') {
      final amount = (payment.totalMinor - payment.collectedMinor).clamp(
        0,
        payment.totalMinor,
      );
      return 'Remaining at pickup: \u20b9${(amount / 100).toStringAsFixed(2)}. Pay only for uncollected items.';
    }
    if (orderStatus == 'cancelled') {
      return 'Order cancelled. Do not make another payment.';
    }
    if (_error != null) return 'Check payment status before paying again.';
    if (payment.method == 'razorpay') {
      return payment.status == 'failed'
          ? 'The last online attempt failed. Do not pay at pickup.'
          : 'Online payment selected. Do not pay again at pickup.';
    }
    return payable
        ? 'Pay at pickup, or choose an online test payment below.'
        : 'Pay at pickup.';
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
        ['pending', 'failed'].contains(payment.status) &&
        !payment.awaitingCapture &&
        payment.totalMinor >= 100 &&
        orderStatus == 'placed';
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Order payment')),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          children: [
            const Icon(
              Icons.payments_outlined,
              size: 40,
              semanticLabel: 'Order payment',
            ),
            const SizedBox(height: 12),
            Text(
              'Order #${widget.order.orderReference}',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              payment == null
                  ? widget.order.formattedTotal
                  : '\u20b9${(payment.totalMinor / 100).toStringAsFixed(2)}',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (payment != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      payment.awaitingCapture
                          ? 'Payment status: PROCESSING'
                          : 'Payment status: ${payment.status.toUpperCase()}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _guidance(payment, orderStatus, payable),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13),
                    ),
                    if (!payment.onlineEnabled &&
                        orderStatus == 'placed' &&
                        ['pending', 'failed'].contains(payment.status))
                      const Text(
                        'Online test payments are not configured yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            if (_busy)
              const LinearProgressIndicator(
                semanticsLabel: 'Confirming payment',
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ),
            if (_expired)
              FilledButton.icon(
                onPressed: _busy ? null : _signIn,
                icon: const Icon(Icons.login, size: 20),
                label: const Text('Sign in again'),
              ),
            if (payable)
              FilledButton.icon(
                onPressed: _busy ? null : _pay,
                icon: const Icon(Icons.lock_outline, size: 20),
                label: const Text('Pay online — test mode'),
              ),
            if (payable) const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh, size: 20),
              label: const Text('Refresh payment status'),
            ),
            const SizedBox(height: 24),
            const Text(
              'Test mode only. No real money is charged. Payment is confirmed by the server after capture.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
