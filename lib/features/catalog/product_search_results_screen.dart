import 'package:flutter/material.dart';

import 'data/staff_catalog_repository.dart';
import 'discovery_screen.dart';

/// Search entry point backed by the protected staff catalog.
class ProductSearchResultsScreen extends StatelessWidget {
  const ProductSearchResultsScreen({
    super.key,
    required this.query,
    this.repository,
    this.sessionToken,
  });

  final String query;
  final StaffCatalogRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  Widget build(BuildContext context) => DiscoveryScreen(
    initialQuery: query,
    repository: repository,
    sessionToken: sessionToken,
  );
}
