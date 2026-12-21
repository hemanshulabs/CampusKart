import 'dart:math';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/cart/campus_cart.dart';
import '../../core/config/app_theme.dart';
import '../auth/sign_in_screen.dart';
import '../orders/data/staff_order_repository.dart';
import '../orders/order_confirmation_screen.dart';
import 'data/staff_cart_repository.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, this.repository, this.sessionToken});

  final StaffCartRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late final StaffCartRepository _cartRepository;
  final StaffOrderRepository _orderRepository = StaffOrderRepository();
  final String _idempotencyKey =
      '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
  CampusCart? _cart;
  String? _error;
  bool _loading = true;
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    _cartRepository = widget.repository ?? StaffCartRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCart());
  }

  Future<String> _token() async {
    final tokenProvider = widget.sessionToken;
    if (tokenProvider != null) return tokenProvider();
    return (await ClerkAuth.of(context, listen: false).sessionToken()).jwt;
  }

  Future<void> _loadCart() async {
    try {
      final cart = await _cartRepository.get(await _token());
      if (!mounted) return;
      setState(() {
        _cart = cart;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is CampusApiException && error.statusCode == 401
            ? 'Your session has expired. Sign in again to review your order.'
            : error is CampusApiException
            ? 'Checkout is temporarily unavailable. Retry when the service is ready.'
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart checkout load failed: $error');
    }
  }

  Future<void> _placeOrder() async {
    setState(() => _placing = true);
    try {
      final order = await _orderRepository.place(
        await _token(),
        _idempotencyKey,
      );
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => OrderConfirmationScreen(order: order),
        ),
        (route) => route.isFirst,
      );
    } on CampusApiException catch (error) {
      if (!mounted) return;
      setState(() => _placing = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
      await _loadCart();
    } catch (error) {
      debugPrint('CampusKart checkout submission failed: $error');
      if (!mounted) return;
      setState(() => _placing = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Unable to confirm your order. Please retry.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = _cart;
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(title: const Text('Checkout')),
      body: RefreshIndicator(
        onRefresh: _loadCart,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading checkout details',
                ),
              )
            : _error != null
            ? CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildError(),
                  ),
                ],
              )
            : cart == null || cart.items.isEmpty
            ? CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: const Center(child: Text('Your basket is empty.')),
                  ),
                ],
              )
            : _buildContent(cart),
      ),
      bottomNavigationBar: cart == null || cart.items.isEmpty || _error != null
          ? null
          : _buildSubmitBar(cart),
    );
  }

  Widget _buildContent(CampusCart cart) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
    children: [
      const Text(
        'Pickup Details',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 16),
      _infoCard(
        Icons.storefront_rounded,
        'Campus pickup',
        'Your confirmed collection point and pickup window appear after placing the order.',
      ),
      const SizedBox(height: 24),
      const Text(
        'Order Summary',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: KartColors.line),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            ...cart.items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _summaryRow(
                  '${item.quantity}x ${item.name}',
                  item.formattedLineTotal,
                ),
              ),
            ),
            const Divider(color: KartColors.line),
            _summaryRow(
              'Total',
              '₹${(cart.subtotalMinor / 100).toStringAsFixed(2)}',
              bold: true,
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      _infoCard(
        Icons.payments_rounded,
        'Pay at pickup',
        'Use the approved method at collection, or open Payment options after placing your order for a Razorpay test payment.',
      ),
    ],
  );

  Widget _infoCard(IconData icon, String title, String detail) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: KartColors.canvas,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: KartColors.primary, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(
                detail,
                style: const TextStyle(
                  color: KartColors.muted,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _summaryRow(String label, String amount, {bool bold = false}) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
      Text(
        amount,
        style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600),
      ),
    ],
  );

  Widget _buildSubmitBar(CampusCart cart) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: FilledButton(
          onPressed: _placing ? null : _placeOrder,
          child: _placing
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                    semanticsLabel: 'Placing order',
                  ),
                )
              : Text(
                  'Place order • ₹${(cart.subtotalMinor / 100).toStringAsFixed(2)}',
                ),
        ),
      ),
    ),
  );

  Widget _buildError() {
    final isExpired = _error!.contains('session has expired');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
              size: 42,
              color: KartColors.muted,
              semanticLabel: isExpired
                  ? 'Session expired'
                  : 'Checkout unavailable',
            ),
            const SizedBox(height: 14),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: KartColors.muted, height: 1.45),
            ),
            const SizedBox(height: 18),
            FilledButton.tonalIcon(
              onPressed: isExpired
                  ? () async {
                      await ClerkAuth.of(context, listen: false).signOut();
                      if (!mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const SignInScreen()),
                        (route) => false,
                      );
                    }
                  : () {
                      setState(() {
                        _loading = true;
                        _error = null;
                      });
                      _loadCart();
                    },
              icon: Icon(
                isExpired ? Icons.login_rounded : Icons.refresh_rounded,
              ),
              label: Text(isExpired ? 'Sign in' : 'Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
