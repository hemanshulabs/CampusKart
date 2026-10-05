import 'package:flutter/material.dart';

import 'data/staff_catalog_repository.dart';
import 'discovery_screen.dart';

/// Category entry point backed by the protected staff catalog.
class ProductCategoryListingScreen extends StatelessWidget {
  const ProductCategoryListingScreen({
    super.key,
    required this.categoryName,
    this.repository,
    this.sessionToken,
  });

  final String categoryName;
  final StaffCatalogRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  Widget build(BuildContext context) => DiscoveryScreen(
    initialCategoryName: categoryName,
    repository: repository,
    sessionToken: sessionToken,
  );
}
