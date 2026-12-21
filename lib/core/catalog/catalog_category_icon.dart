import 'package:flutter/material.dart';

import '../config/app_theme.dart';

/// Maps server-owned category names to a consistent visual treatment.
/// Unknown categories keep a neutral fallback icon so admins can add categories
/// without requiring a client release.
IconData catalogCategoryIcon(String categoryName) {
  switch (categoryName.trim().toLowerCase()) {
    case 'vegetables':
      return Icons.eco_outlined;
    case 'fruits':
      return Icons.apple_outlined;
    case 'groceries':
      return Icons.shopping_bag_outlined;
    case 'beverages':
      return Icons.local_cafe_outlined;
    case 'stationery':
      return Icons.menu_book_outlined;
    case 'office supplies':
      return Icons.business_center_outlined;
    default:
      return Icons.category_outlined;
  }
}

Widget catalogCategoryIconView(
  String categoryName, {
  double size = 24,
  Color? color,
  String? semanticLabel,
}) {
  return Icon(
    catalogCategoryIcon(categoryName),
    size: size,
    color: color ?? KartColors.primary,
    semanticLabel: semanticLabel ?? '$categoryName category',
  );
}
