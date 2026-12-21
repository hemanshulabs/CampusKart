import 'package:flutter/material.dart';

import '../../../core/catalog/catalog_product.dart';
import '../../../core/catalog/catalog_category_icon.dart';
import '../../../core/config/app_theme.dart';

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

/// Both grids use 16 logical pixels of horizontal inset per side.
SliverGridDelegate productGridLayout(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width - 32;
  final scaler = MediaQuery.textScalerOf(context);
  final columns = ((width + 12) / (scaler.scale(14) > 21 ? 245 : 154))
      .floor()
      .clamp(1, 5);
  final cell = (width - 12 * (columns - 1)) / columns;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    mainAxisSpacing: 14,
    crossAxisSpacing: 12,
    mainAxisExtent:
        cell * .78 +
        45 +
        scaler.scale(15) * 2.5 +
        scaler.scale(17) * 1.5 +
        scaler.scale(12) * 1.5,
  );
}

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

    return Material(
      color: KartColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: KartColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: (product.imageUrl ?? '').trim().isEmpty
                      ? Semantics(
                          label: 'No product image',
                          excludeSemantics: true,
                          child: ColoredBox(
                            color: KartColors.subtle,
                            child: Center(
                              child: catalogCategoryIconView(
                                product.categoryName,
                                size: 34,
                                color: KartColors.muted,
                              ),
                            ),
                          ),
                        )
                      : ProductImage(
                          imageUrl: product.imageUrl,
                          productName: product.name,
                          fit: BoxFit.contain,
                          placeholderColor: KartColors.surface,
                        ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -.3,
                      color: KartColors.ink,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: inStock
                              ? KartColors.success
                              : KartColors.danger,
                        ),
                        child: const SizedBox.square(dimension: 6),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          stockLabel,
                          semanticsLabel: 'Stock status: $stockLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.25,
                            fontWeight: FontWeight.w500,
                            color: inStock
                                ? KartColors.success
                                : KartColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: product.formattedPrice,
                            style: const TextStyle(
                              color: KartColors.ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.35,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                            children: [
                              TextSpan(
                                text: ' / ${product.unit}',
                                style: const TextStyle(
                                  color: KartColors.muted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          color: KartColors.primarySoft,
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: KartColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
