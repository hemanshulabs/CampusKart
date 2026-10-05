import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_product.dart';
import '../../core/config/app_theme.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key, required this.productId});

  final String productId;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  final CampusApiClient _apiClient = CampusApiClient();
  CampusProduct? _product;
  String? _error;
  bool _loading = true;
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProduct());
  }

  Future<void> _loadProduct() async {
    try {
      final auth = ClerkAuth.of(context, listen: false);
      final token = (await auth.sessionToken()).jwt;
      final product = await _apiClient.getProduct(token, widget.productId);
      if (!mounted) return;
      setState(() {
        _product = product;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'This product is unavailable. Please try again.';
      });
      debugPrint('CampusKart product detail load failed: $error');
    }
  }

  Future<void> _addToCart() async {
    final product = _product;
    if (product == null) return;
    try {
      final auth = ClerkAuth.of(context, listen: false);
      await _apiClient.updateCartItem(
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(title: const Text('Product details')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _buildError()
          : _buildProduct(_product!),
      bottomNavigationBar: _product == null ? null : _buildBottomAction(),
    );
  }

  Widget _buildProduct(CampusProduct product) {
    final inStock = product.stockQuantity > 0;
    return SingleChildScrollView(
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
                      ),
                    ),
                  )
                : Image.network(
                    product.imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const ColoredBox(
                          color: KartColors.canvas,
                          child: Center(
                            child: Icon(Icons.broken_image_outlined),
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
                Container(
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
                onPressed: inStock ? _addToCart : null,
                child: const Text('Add to basket'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() => Center(
    child: FilledButton.tonalIcon(
      onPressed: () {
        setState(() {
          _loading = true;
          _error = null;
        });
        _loadProduct();
      },
      icon: const Icon(Icons.refresh_rounded),
      label: Text(_error!),
    ),
  );
}
