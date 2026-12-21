import 'package:flutter/material.dart';

import '../../../core/catalog/catalog_product.dart';
import '../../../core/config/app_theme.dart';
import '../../../core/widgets/kart_ui.dart';

/// Displays a product photo with graceful loading, missing, and error states.
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.imageUrl,
    required this.productName,
    this.fit = BoxFit.cover,
    this.iconSize = 38,
    this.placeholderColor = KartColors.subtle,
    this.iconColor = KartColors.muted,
  });

  final String? imageUrl;
  final String productName;
  final BoxFit fit;
  final double iconSize;
  final Color placeholderColor;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url == null || url.isEmpty) {
      return ColoredBox(
        color: placeholderColor,
        child: Center(
          child: Icon(
            Icons.shopping_basket_outlined,
            size: iconSize,
            color: iconColor,
            semanticLabel: 'No product image',
          ),
        ),
      );
    }

    return ColoredBox(
      color: placeholderColor,
      child: Image.network(
        url,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        semanticLabel: 'Product image for $productName',
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: iconColor,
                value: progress.expectedTotalBytes != null
                    ? progress.cumulativeBytesLoaded /
                          progress.expectedTotalBytes!
                    : null,
              ),
            ),
          );
        },
        errorBuilder: (_, _, _) => Center(
          child: Icon(
            Icons.broken_image_outlined,
            size: iconSize,
            color: iconColor,
            semanticLabel: 'Failed to load product image',
          ),
        ),
      ),
    );
  }
}

/// Full-screen interactive viewer for inspecting a product photo uncropped.
class ProductImageViewerScreen extends StatelessWidget {
  const ProductImageViewerScreen({
    super.key,
    required this.imageUrl,
    required this.productName,
  });

  final String imageUrl;
  final String productName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E0E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E0E),
        foregroundColor: Colors.white,
        shape: const Border(),
        leading: IconButton(
          tooltip: 'Close full screen image',
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          productName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Center(
            child: ProductImage(
              imageUrl: imageUrl,
              productName: productName,
              fit: BoxFit.contain,
              iconSize: 64,
              placeholderColor: const Color(0xFF0E0E0E),
              iconColor: Colors.white54,
            ),
          ),
        ),
      ),
    );
  }
}

/// Flat, edge-to-edge 2-column grid card shared by Staff Home and Catalog.
class StaffProductGridCard extends StatelessWidget {
  const StaffProductGridCard({
    super.key,
    required this.product,
    required this.onTap,
    this.showStockCount = false,
  });

  final CampusProduct product;
  final VoidCallback onTap;
  final bool showStockCount;

  @override
  Widget build(BuildContext context) {
    final inStock = product.stockQuantity > 0;
    final stockLabel = inStock
        ? (showStockCount ? '${product.stockQuantity} available' : 'In stock')
        : 'Out of stock';

    return KartCard(
      padding: EdgeInsets.zero,
      radius: KartRadii.lg,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ProductImage(
              imageUrl: product.imageUrl,
              productName: product.name,
              fit: BoxFit.cover,
              iconSize: 38,
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 11, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    height: 1.22,
                    color: KartColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${product.formattedPrice} / ${product.unit}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: KartColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 3),
                Semantics(
                  label: 'Stock status: $stockLabel',
                  child: Text(
                    stockLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: inStock ? KartColors.success : KartColors.danger,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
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
}
