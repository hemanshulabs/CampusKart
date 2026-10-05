import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/cart/campus_cart.dart';
import '../../core/config/app_theme.dart';
import 'checkout_screen.dart';

class ShoppingCartScreen extends StatefulWidget {
  const ShoppingCartScreen({super.key});

  @override
  State<ShoppingCartScreen> createState() => _ShoppingCartScreenState();
}

class _ShoppingCartScreenState extends State<ShoppingCartScreen> {
  final CampusApiClient _apiClient = CampusApiClient();
  CampusCart? _cart;
  String? _error;
  bool _loading = true;
  bool _updating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCart());
  }

  Future<String> _token() async {
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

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
        _error = 'Unable to load your basket. Check your connection and retry.';
      });
      debugPrint('CampusKart cart load failed: $error');
    }
  }

  Future<void> _updateItem(CampusCartItem item, int quantity) async {
    if (quantity < 1 || quantity > item.stockQuantity) return;
    setState(() => _updating = true);
    try {
      final cart = await _apiClient.updateCartItem(
        await _token(),
        item.productId,
        quantity,
      );
      if (!mounted) return;
      setState(() => _cart = cart);
    } on CampusApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _removeItem(CampusCartItem item) async {
    setState(() => _updating = true);
    try {
      final cart = await _apiClient.removeCartItem(
        await _token(),
        item.productId,
      );
      if (mounted) setState(() => _cart = cart);
    } on CampusApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _clearCart() async {
    setState(() => _updating = true);
    try {
      final cart = await _apiClient.clearCart(await _token());
      if (mounted) setState(() => _cart = cart);
    } on CampusApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final cart = _cart;
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(
        title: const Text('Your basket'),
        actions: [
          if (cart != null && cart.items.isNotEmpty)
            TextButton(
              onPressed: _updating ? null : _clearCart,
              child: const Text('Clear'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _buildError()
          : cart == null || cart.items.isEmpty
          ? _buildEmpty()
          : _buildCart(cart),
      bottomNavigationBar: cart == null || cart.items.isEmpty
          ? null
          : _buildCheckoutBar(cart),
    );
  }

  Widget _buildCart(CampusCart cart) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4E5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              color: Color(0xFFB37B00),
              size: 18,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Prices and availability are checked against the live catalog when you update your basket.',
                style: TextStyle(color: Color(0xFF8A5F00), fontSize: 12),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      ...cart.items.map(_buildCartItem),
    ],
  );

  Widget _buildCartItem(CampusCartItem item) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 64,
          width: 64,
          decoration: BoxDecoration(
            color: KartColors.canvas,
            borderRadius: BorderRadius.circular(12),
          ),
          child: item.imageUrl == null
              ? const Icon(
                  Icons.shopping_basket_outlined,
                  color: KartColors.muted,
                )
              : Image.network(item.imageUrl!, fit: BoxFit.cover),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove item',
                    onPressed: _updating ? null : () => _removeItem(item),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              Text(
                item.categoryName,
                style: const TextStyle(color: KartColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 7),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    item.formattedLineTotal,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  _QuantityControl(
                    quantity: item.quantity,
                    canIncrease: item.quantity < item.stockQuantity,
                    enabled: !_updating,
                    onChanged: (value) => _updateItem(item, value),
                  ),
                ],
              ),
              if (!item.available)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Quantity exceeds current stock.',
                    style: TextStyle(color: KartColors.primary, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buildCheckoutBar(CampusCart cart) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Subtotal',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                '₹${(cart.subtotalMinor / 100).toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: cart.items.every((item) => item.available)
                  ? () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                    )
                  : null,
              child: const Text('Continue to checkout'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildEmpty() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.shopping_basket_outlined,
          size: 80,
          color: KartColors.muted,
        ),
        const SizedBox(height: 16),
        const Text(
          'Your basket is empty',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'Find some campus essentials to get started.',
          style: TextStyle(color: KartColors.muted),
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Start shopping'),
        ),
      ],
    ),
  );

  Widget _buildError() => Center(
    child: FilledButton.tonalIcon(
      onPressed: () {
        setState(() {
          _loading = true;
          _error = null;
        });
        _loadCart();
      },
      icon: const Icon(Icons.refresh_rounded),
      label: Text(_error!),
    ),
  );
}

class _QuantityControl extends StatelessWidget {
  const _QuantityControl({
    required this.quantity,
    required this.canIncrease,
    required this.enabled,
    required this.onChanged,
  });

  final int quantity;
  final bool canIncrease;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 32,
    decoration: BoxDecoration(
      color: KartColors.canvas,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        IconButton(
          tooltip: 'Decrease quantity',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32),
          onPressed: enabled && quantity > 1
              ? () => onChanged(quantity - 1)
              : null,
          icon: const Icon(Icons.remove, size: 16),
        ),
        Text('$quantity', style: const TextStyle(fontWeight: FontWeight.w700)),
        IconButton(
          tooltip: 'Increase quantity',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32),
          onPressed: enabled && canIncrease
              ? () => onChanged(quantity + 1)
              : null,
          icon: const Icon(Icons.add, size: 16),
        ),
      ],
    ),
  );
}
