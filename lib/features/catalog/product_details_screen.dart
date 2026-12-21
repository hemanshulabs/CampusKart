import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_product.dart';
import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
import '../auth/sign_in_screen.dart';
import '../cart/data/staff_cart_repository.dart';
import 'data/staff_catalog_repository.dart';
import 'widgets/product_image.dart';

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
      KartToast.success(context, 'Added to your basket.');
    } on CampusApiException catch (error) {
      if (mounted) KartToast.error(context, error.message);
    } catch (error) {
      debugPrint('CampusKart add-to-basket failed: $error');
      if (mounted) {
        KartToast.error(context, 'Unable to update your basket.');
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
          _buildHeroImage(product),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.categoryName.toUpperCase(),
                  style: const TextStyle(
                    color: KartColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  product.name,
                  style: const TextStyle(
                    fontSize: 26,
                    height: 1.12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${product.formattedPrice} / ${product.unit}',
                  style: const TextStyle(
                    color: KartColors.ink,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 18),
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
                const SizedBox(height: 20),
                Semantics(
                  label: inStock
                      ? 'Stock status: ${product.stockQuantity} available for campus pickup'
                      : 'Stock status: Currently out of stock',
                  child: KartBanner(
                    tone: inStock ? KartTone.success : KartTone.danger,
                    icon: inStock
                        ? Icons.check_circle_outline_rounded
                        : Icons.remove_circle_outline_rounded,
                    message: inStock
                        ? '${product.stockQuantity} available for campus pickup'
                        : 'Currently out of stock',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroImage(CampusProduct product) {
    final url = product.imageUrl?.trim();
    final hasImage = url != null && url.isNotEmpty;
    final image = SizedBox(
      height: 300,
      width: double.infinity,
      child: ProductImage(
        imageUrl: url,
        productName: product.name,
        fit: BoxFit.contain,
        iconSize: 72,
      ),
    );
    if (!hasImage) return image;

    return Semantics(
      button: true,
      label: 'View full screen image for ${product.name}',
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ProductImageViewerScreen(
              imageUrl: url,
              productName: product.name,
            ),
          ),
        ),
        child: Stack(
          children: [
            image,
            Positioned(
              right: 12,
              bottom: 12,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: KartColors.ink.withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.open_in_full_rounded,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomAction() {
    final product = _product!;
    final inStock = product.stockQuantity > 0;
    return KartBottomDock(
      child: Row(
        children: [
          KartQuantityStepper(
            quantity: _quantity,
            canIncrease: inStock && _quantity < product.stockQuantity,
            enabled: !_adding,
            onChanged: (value) => setState(() => _quantity = value),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: inStock && !_adding ? _addToCart : null,
                child: _adding
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                          semanticsLabel: 'Adding to basket',
                        ),
                      )
                    : Text(inStock ? 'Add to basket' : 'Out of stock'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    final isExpired = _error!.contains('session has expired');
    return KartStateView(
      icon: isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
      tone: isExpired ? KartTone.warning : KartTone.neutral,
      semanticLabel: isExpired
          ? 'Session expired'
          : 'Product details unavailable',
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
              _loadProduct();
            },
    );
  }
}
