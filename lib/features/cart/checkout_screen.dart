import 'dart:math';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/cart/campus_cart.dart';
import '../../core/config/app_theme.dart';
import '../orders/order_confirmation_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final CampusApiClient _apiClient = CampusApiClient();
  final String _idempotencyKey =
      '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
  CampusCart? _cart;
  String? _error;
  bool _loading = true;
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCart());
  }

  Future<String> _token() async =>
      (await ClerkAuth.of(context, listen: false).sessionToken()).jwt;

  Future<void> _loadCart() async {
    try {
      final cart = await _apiClient.getCart(await _token());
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
        _error = 'Unable to load the latest basket. Please retry.';
      });
      debugPrint('CampusKart checkout load failed: $error');
    }
  }

  Future<void> _placeOrder() async {
    setState(() => _placing = true);
    try {
      final order = await _apiClient.placeOrder(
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = _cart;
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(title: const Text('Checkout')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: FilledButton.tonalIcon(
                onPressed: () {
                  setState(() => _loading = true);
                  _loadCart();
                },
                icon: const Icon(Icons.refresh_rounded),
                label: Text(_error!),
              ),
            )
          : cart == null || cart.items.isEmpty
          ? const Center(child: Text('Your basket is empty.'))
          : _buildContent(cart),
      bottomNavigationBar: cart == null || cart.items.isEmpty || _error != null
          ? null
          : _buildSubmitBar(cart),
    );
  }

  Widget _buildContent(CampusCart cart) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      const Text(
        'Pickup Details',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 16),
      _infoCard(Icons.storefront_rounded, 'Main Canteen', '13:00 - 13:30'),
      const SizedBox(height: 32),
      const Text(
        'Order Summary',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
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
      const SizedBox(height: 32),
      _infoCard(
        Icons.payments_rounded,
        'Pay at pickup',
        'Pay via college ID or cash when you collect your order.',
      ),
    ],
  );

  Widget _infoCard(IconData icon, String title, String detail) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: KartColors.canvas,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(icon, color: KartColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(detail, style: const TextStyle(color: KartColors.muted)),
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
                  ),
                )
              : Text(
                  'Place order • ₹${(cart.subtotalMinor / 100).toStringAsFixed(2)}',
                ),
        ),
      ),
    ),
  );
}
