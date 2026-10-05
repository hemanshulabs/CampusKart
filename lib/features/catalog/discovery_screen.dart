import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_category.dart';
import '../../core/catalog/catalog_product.dart';
import '../../core/config/app_theme.dart';
import 'product_details_screen.dart';

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({super.key});

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final CampusApiClient _apiClient = CampusApiClient();
  final TextEditingController _searchController = TextEditingController();
  List<CatalogCategory> _categories = const [];
  List<CampusProduct> _products = const [];
  String? _selectedCategoryId;
  String _query = '';
  String _sort = 'name';
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  static const _pageSize = 24;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _loadCatalog(reset: true),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog({required bool reset}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    try {
      final auth = ClerkAuth.of(context, listen: false);
      final token = (await auth.sessionToken()).jwt;
      if (reset && _categories.isEmpty) {
        _categories = await _apiClient.getCategories(token);
      }
      final offset = reset ? 0 : _products.length;
      final products = await _apiClient.getProducts(
        token,
        query: _query,
        categoryId: _selectedCategoryId,
        limit: _pageSize,
        offset: offset,
      );
      if (!mounted) return;
      setState(() {
        _products = reset ? products : [..._products, ...products];
        _hasMore = products.length == _pageSize;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = 'Catalog unavailable. Check your connection and retry.';
      });
      debugPrint('CampusKart discovery load failed: $error');
    }
  }

  void _submitSearch(String value) {
    _query = value.trim();
    _loadCatalog(reset: true);
  }

  List<CampusProduct> get _sortedProducts {
    final products = [..._products];
    products.sort((a, b) {
      if (_sort == 'price') return a.priceMinor.compareTo(b.priceMinor);
      if (_sort == 'stock') return b.stockQuantity.compareTo(a.stockQuantity);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return products;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.canvas,
      appBar: AppBar(title: const Text('Campus catalog')),
      body: RefreshIndicator(
        onRefresh: () => _loadCatalog(reset: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildSearch()),
            SliverToBoxAdapter(child: _buildCategoryFilters()),
            SliverToBoxAdapter(child: _buildSortRow()),
            if (_loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              SliverFillRemaining(hasScrollBody: false, child: _buildError())
            else if (_sortedProducts.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: _buildEmpty())
            else ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: .72,
                  ),
                  itemCount: _sortedProducts.length,
                  itemBuilder: (context, index) =>
                      _ProductCard(product: _sortedProducts[index]),
                ),
              ),
              SliverToBoxAdapter(child: _buildLoadMore()),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSearch() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
    child: TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onSubmitted: _submitSearch,
      decoration: InputDecoration(
        hintText: 'Search products',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _searchController.clear();
                  _submitSearch('');
                },
                icon: const Icon(Icons.close_rounded),
              ),
      ),
    ),
  );

  Widget _buildCategoryFilters() => SizedBox(
    height: 48,
    child: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      scrollDirection: Axis.horizontal,
      children: [
        _categoryChip(label: 'All', categoryId: null),
        ..._categories.map(
          (category) =>
              _categoryChip(label: category.name, categoryId: category.id),
        ),
      ],
    ),
  );

  Widget _categoryChip({required String label, required String? categoryId}) {
    final selected = _selectedCategoryId == categoryId;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          if (selected) return;
          setState(() => _selectedCategoryId = categoryId);
          _loadCatalog(reset: true);
        },
      ),
    );
  }

  Widget _buildSortRow() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '${_products.length}${_hasMore ? '+' : ''} products',
          style: const TextStyle(
            color: KartColors.muted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _sort,
            isDense: true,
            onChanged: (value) {
              if (value != null) setState(() => _sort = value);
            },
            items: const [
              DropdownMenuItem(value: 'name', child: Text('Name')),
              DropdownMenuItem(value: 'price', child: Text('Price')),
              DropdownMenuItem(value: 'stock', child: Text('Availability')),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buildLoadMore() {
    if (!_hasMore) return const SizedBox(height: 20);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      child: SizedBox(
        height: 46,
        child: OutlinedButton(
          onPressed: _loadingMore ? null : () => _loadCatalog(reset: false),
          child: _loadingMore
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Load more products'),
        ),
      ),
    );
  }

  Widget _buildError() => Center(
    child: FilledButton.tonalIcon(
      onPressed: () => _loadCatalog(reset: true),
      icon: const Icon(Icons.refresh_rounded),
      label: Text(_error!),
    ),
  );

  Widget _buildEmpty() => const Center(
    child: Padding(
      padding: EdgeInsets.all(28),
      child: Text(
        'No products match this search yet.',
        textAlign: TextAlign.center,
        style: TextStyle(color: KartColors.muted, height: 1.4),
      ),
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product});

  final CampusProduct product;

  @override
  Widget build(BuildContext context) {
    final inStock = product.stockQuantity > 0;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ProductDetailsScreen(productId: product.id),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                color: KartColors.canvas,
                child: product.imageUrl == null
                    ? const Center(
                        child: Icon(
                          Icons.shopping_basket_outlined,
                          size: 44,
                          color: KartColors.muted,
                        ),
                      )
                    : Image.network(
                        product.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const Center(
                              child: Icon(Icons.broken_image_outlined),
                            ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${product.formattedPrice} / ${product.unit}',
                    style: const TextStyle(
                      color: KartColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    inStock
                        ? '${product.stockQuantity} available'
                        : 'Out of stock',
                    style: TextStyle(
                      color: inStock
                          ? Colors.green.shade700
                          : KartColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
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
