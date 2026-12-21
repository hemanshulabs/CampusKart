import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/cart/campus_cart.dart';
import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
import '../auth/sign_in_screen.dart';
import 'data/staff_cart_repository.dart';
import 'checkout_screen.dart';

class ShoppingCartScreen extends StatefulWidget {
  const ShoppingCartScreen({super.key, this.repository, this.sessionToken});

  final StaffCartRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<ShoppingCartScreen> createState() => _ShoppingCartScreenState();
}

class _ShoppingCartScreenState extends State<ShoppingCartScreen> {
  late final StaffCartRepository _cartRepository;
  CampusCart? _cart;
  String? _error;
  bool _loading = true;
  bool _updating = false;

  @override
  void initState() {
    super.initState();
    _cartRepository = widget.repository ?? StaffCartRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCart());
  }

  Future<String> _token() async {
    final tokenProvider = widget.sessionToken;
    if (tokenProvider != null) return tokenProvider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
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
            ? 'Your session has expired. Sign in again to view your basket.'
            : error is CampusApiException
            ? 'Your basket is temporarily unavailable. Retry when the service is ready.'
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart cart load failed: $error');
    }
  }

  Future<void> _updateItem(CampusCartItem item, int quantity) async {
    if (quantity < 1 || quantity > item.stockQuantity) return;
    setState(() => _updating = true);
    try {
      final cart = await _cartRepository.setQuantity(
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
      final cart = await _cartRepository.remove(await _token(), item.productId);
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
      final cart = await _cartRepository.clear(await _token());
      if (mounted) setState(() => _cart = cart);
    } on CampusApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  void _showMessage(String message) => KartToast.error(context, message);

  @override
  Widget build(BuildContext context) {
    final cart = _cart;
    return Scaffold(
      backgroundColor: KartColors.canvas,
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
      body: RefreshIndicator(
        onRefresh: _loadCart,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading basket',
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
                    child: _buildEmpty(),
                  ),
                ],
              )
            : _buildCart(cart),
      ),
      bottomNavigationBar: cart == null || cart.items.isEmpty
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_updating)
                  Semantics(
                    label: 'Updating basket',
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                _buildCheckoutBar(cart),
              ],
            ),
    );
  }

  Widget _buildCart(CampusCart cart) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
    children: [
      KartSectionHeader(
        title:
            '${cart.items.length} item${cart.items.length == 1 ? '' : 's'} in your basket',
      ),
      const SizedBox(height: 10),
      const KartBanner(
        tone: KartTone.warning,
        message:
            'Prices and availability are checked against the live catalog when you update your basket.',
      ),
      const SizedBox(height: 12),
      ...cart.items.map(_buildCartItem),
    ],
  );

  Widget _buildCartItem(CampusCartItem item) => KartCard(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 68,
          width: 68,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: KartColors.subtle,
            borderRadius: BorderRadius.circular(KartRadii.md),
          ),
          child: item.imageUrl == null
              ? const Icon(
                  Icons.shopping_basket_outlined,
                  color: KartColors.muted,
                  semanticLabel: 'No product image',
                )
              : Image.network(
                  item.imageUrl!,
                  fit: BoxFit.cover,
                  semanticLabel: 'Product image for ${item.name}',
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      semanticLabel: 'Failed to load product image',
                    ),
                  ),
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove item',
                    visualDensity: VisualDensity.compact,
                    onPressed: _updating ? null : () => _removeItem(item),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: KartColors.muted,
                    ),
                  ),
                ],
              ),
              Text(
                item.categoryName,
                style: const TextStyle(color: KartColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    item.formattedLineTotal,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  KartQuantityStepper(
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
                    style: TextStyle(
                      color: KartColors.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buildCheckoutBar(CampusCart cart) => KartBottomDock(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const KartInfoRow(label: 'Campus pickup', value: 'Free'),
        const SizedBox(height: 6),
        KartInfoRow(
          label: 'Subtotal',
          value: '₹${(cart.subtotalMinor / 100).toStringAsFixed(2)}',
          bold: true,
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 50,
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
  );

  Widget _buildEmpty() => KartStateView(
    icon: Icons.shopping_basket_outlined,
    semanticLabel: 'Empty basket',
    title: 'Your basket is empty',
    message: 'Find some campus essentials to get started.',
    actionLabel: 'Start shopping',
    actionIcon: Icons.storefront_outlined,
    onAction: () => Navigator.pop(context),
  );

  Widget _buildError() {
    final isExpired = _error!.contains('session has expired');
    return KartStateView(
      icon: isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
      tone: isExpired ? KartTone.warning : KartTone.neutral,
      semanticLabel: isExpired ? 'Session expired' : 'Basket unavailable',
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
