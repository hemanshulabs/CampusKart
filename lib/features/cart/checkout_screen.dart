import 'dart:math';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/cart/campus_cart.dart';
import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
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
      KartToast.error(context, error.message);
      await _loadCart();
    } catch (error) {
      debugPrint('CampusKart checkout submission failed: $error');
      if (!mounted) return;
      setState(() => _placing = false);
      KartToast.error(context, 'Unable to confirm your order. Please retry.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = _cart;
    return Scaffold(
      backgroundColor: KartColors.canvas,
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
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
    children: [
      const KartSectionHeader(title: 'Pickup Details'),
      const SizedBox(height: 10),
      const KartCard(
        child: _CheckoutInfoRow(
          icon: Icons.storefront_outlined,
          title: 'Campus pickup',
          detail:
              'You will see the collection point and pickup time after you place your order.',
        ),
      ),
      const SizedBox(height: 20),
      const KartSectionHeader(title: 'Order Summary'),
      const SizedBox(height: 10),
      KartCard(
        child: Column(
          children: [
            for (var i = 0; i < cart.items.length; i++) ...[
              if (i > 0) const Divider(height: 24),
              KartInfoRow(
                label: '${cart.items[i].quantity}× ${cart.items[i].name}',
                value: cart.items[i].formattedLineTotal,
              ),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(),
            ),
            KartInfoRow(
              label: 'Total',
              value: '₹${(cart.subtotalMinor / 100).toStringAsFixed(2)}',
              bold: true,
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const KartCard(
        child: _CheckoutInfoRow(
          icon: Icons.payments_outlined,
          title: 'Pay at pickup',
          detail:
              'Pay at collection using the approved method, or choose online test payment after placing your order.',
        ),
      ),
    ],
  );

  Widget _buildSubmitBar(CampusCart cart) => KartBottomDock(
    child: SizedBox(
      width: double.infinity,
      height: 50,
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
  );

  Widget _buildError() {
    final isExpired = _error!.contains('session has expired');
    return KartStateView(
      icon: isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
      tone: isExpired ? KartTone.warning : KartTone.neutral,
      semanticLabel: isExpired ? 'Session expired' : 'Checkout unavailable',
      message: _error!,
      actionLabel: isExpired ? 'Sign in' : 'Retry',
      actionIcon: isExpired ? Icons.login_rounded : Icons.refresh_rounded,
      onAction: isExpired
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
    );
  }
}

class _CheckoutInfoRow extends StatelessWidget {
  const _CheckoutInfoRow({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: KartColors.primarySoft,
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
        child: Icon(icon, color: KartColors.primaryDark, size: 21),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              detail,
              style: const TextStyle(
                color: KartColors.muted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
