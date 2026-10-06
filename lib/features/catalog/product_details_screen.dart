import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_product.dart';
import '../../core/config/app_theme.dart';
import '../auth/sign_in_screen.dart';
import '../cart/data/staff_cart_repository.dart';
import 'data/staff_catalog_repository.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({
    super.key,
    required this.productId,
    this.repository,
    this.sessionToken,
  });

  final String productId;
  final StaffCatalogRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  final StaffCartRepository _cartRepository = StaffCartRepository();
  late final StaffCatalogRepository _catalogRepository;
  CampusProduct? _product;
  String? _error;
  bool _loading = true;
  int _quantity = 1;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _catalogRepository = widget.repository ?? StaffCatalogRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProduct());
  }

  Future<void> _loadProduct() async {
    try {
      final tokenProvider = widget.sessionToken;
      final auth = tokenProvider == null
          ? ClerkAuth.of(context, listen: false)
          : null;
      final token = tokenProvider != null
          ? await tokenProvider()
          : (await auth!.sessionToken()).jwt;
      final product = await _catalogRepository.product(token, widget.productId);
      if (!mounted) return;
      setState(() {
        _product = product;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      final message = error is CampusApiException && error.statusCode == 401
          ? 'Your session has expired. Sign in again to view this product.'
          : error is CampusApiException
          ? 'Product details are temporarily unavailable. Retry when the service is ready.'
          : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      setState(() {
        _loading = false;
        _error = message;
      });
      debugPrint('CampusKart product detail load failed: $error');
    }
  }

  Future<void> _addToCart() async {
    final product = _product;
    if (product == null || _adding) return;
    setState(() => _adding = true);
    try {
      final auth = ClerkAuth.of(context, listen: false);
      await _cartRepository.addProduct(
        (await auth.sessionToken()).jwt,
        product.id,
        _quantity,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Added to your basket.')));
    } on CampusApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (error) {
      debugPrint('CampusKart add-to-basket failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to update your basket.')),
        );
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(title: const Text('Product details')),
      body: RefreshIndicator(
        onRefresh: _loadProduct,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading product details',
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
            : _buildProduct(_product!),
      ),
      bottomNavigationBar: _product == null ? null : _buildBottomAction(),
    );
  }

  Widget _buildProduct(CampusProduct product) {
    final inStock = product.stockQuantity > 0;
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 270,
            child: product.imageUrl == null
                ? const ColoredBox(
                    color: KartColors.canvas,
                    child: Center(
                      child: Icon(
                        Icons.shopping_basket_outlined,
                        size: 92,
                        color: KartColors.muted,
                        semanticLabel: 'No product image',
                      ),
                    ),
                  )
                : Image.network(
                    product.imageUrl!,
                    fit: BoxFit.cover,
                    semanticLabel: 'Product image for ${product.name}',
                    errorBuilder: (context, error, stackTrace) =>
                        const ColoredBox(
                          color: KartColors.canvas,
                          child: Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              semanticLabel: 'Failed to load product image',
                            ),
                          ),
                        ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.categoryName.toUpperCase(),
                  style: const TextStyle(
                    color: KartColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  product.name,
                  style: const TextStyle(
                    fontSize: 28,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.6,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${product.formattedPrice} / ${product.unit}',
                  style: const TextStyle(
                    color: KartColors.primary,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  product.description?.trim().isNotEmpty == true
                      ? product.description!
                      : 'No additional description has been provided for this product.',
                  style: const TextStyle(
                    color: KartColors.muted,
                    fontSize: 14,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 22),
                Semantics(
                  label: inStock
                      ? 'Stock status: ${product.stockQuantity} available for campus pickup'
                      : 'Stock status: Currently out of stock',
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: inStock
                          ? const Color(0xFFE8F3EF)
                          : const Color(0xFFFFF0EE),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          inStock
                              ? Icons.check_circle_outline_rounded
                              : Icons.remove_circle_outline_rounded,
                          color: inStock
                              ? Colors.green.shade700
                              : KartColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          inStock
                              ? '${product.stockQuantity} available for campus pickup'
                              : 'Currently out of stock',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomAction() {
    final product = _product!;
    final inStock = product.stockQuantity > 0;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
        child: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: KartColors.canvas,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Decrease quantity',
                    onPressed: _quantity > 1
                        ? () => setState(() => _quantity--)
                        : null,
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  Text(
                    '$_quantity',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    tooltip: 'Increase quantity',
                    onPressed: inStock && _quantity < product.stockQuantity
                        ? () => setState(() => _quantity++)
                        : null,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: inStock && !_adding ? _addToCart : null,
                child: _adding
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Adding to basket',
                        ),
                      )
                    : const Text('Add to basket'),
              ),
            ),
          ],
        ),
      ),
    );
  }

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
                  : 'Product details unavailable',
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
                      _loadProduct();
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
