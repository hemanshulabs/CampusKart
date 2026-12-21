import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_category.dart';
import '../../core/catalog/catalog_product.dart';
import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
import '../auth/sign_in_screen.dart';
import 'data/staff_catalog_repository.dart';
import 'domain/catalog_category_selection.dart';
import 'domain/catalog_sort.dart';
import 'product_details_screen.dart';

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({
    super.key,
    this.initialQuery = '',
    this.initialCategoryName,
    this.repository,
    this.sessionToken,
  });

  final String initialQuery;
  final String? initialCategoryName;
  final StaffCatalogRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  late final StaffCatalogRepository _repository;
  final TextEditingController _searchController = TextEditingController();
  List<CatalogCategory> _categories = const [];
  List<CampusProduct> _products = const [];
  String? _selectedCategoryId;
  String _query = '';
  CatalogSort _sort = CatalogSort.name;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  static const _pageSize = 24;
  int _requestSequence = 0;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? StaffCatalogRepository();
    _query = widget.initialQuery.trim();
    _searchController.text = _query;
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
    final request = ++_requestSequence;
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    try {
      final sessionToken = widget.sessionToken;
      final auth = sessionToken == null
          ? ClerkAuth.of(context, listen: false)
          : null;
      final token = sessionToken != null
          ? await sessionToken()
          : (await auth!.sessionToken()).jwt;
      if (reset && _categories.isEmpty) {
        final categories = await _repository.categories(token);
        if (!mounted || request != _requestSequence) return;
        if (widget.initialCategoryName != null) {
          _selectedCategoryId = catalogCategoryIdForName(
            categories,
            widget.initialCategoryName!,
          );
          if (_selectedCategoryId == null) {
            setState(() {
              _categories = const [];
              _loading = false;
              _hasMore = false;
              _products = const [];
              _error = 'This category is no longer available.';
            });
            return;
          }
        }
        _categories = categories;
      }
      final offset = reset ? 0 : _products.length;
      final products = await _repository.products(
        token,
        query: _query,
        categoryId: _selectedCategoryId,
        limit: _pageSize,
        offset: offset,
      );
      if (!mounted || request != _requestSequence) return;
      setState(() {
        _products = reset ? products : [..._products, ...products];
        _hasMore = products.length == _pageSize;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || request != _requestSequence) return;
      final message = error is CampusApiException && error.statusCode == 401
          ? 'Your session has expired. Sign in again to browse the catalog.'
          : error is CampusApiException
          ? 'Catalog is temporarily unavailable. Retry when the service is ready.'
          : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = message;
      });
      debugPrint('CampusKart discovery load failed: $error');
    }
  }

  void _submitSearch(String value) {
    _query = value.trim();
    _loadCatalog(reset: true);
  }

  List<CampusProduct> get _sortedProducts =>
      sortCatalogProducts(_products, _sort);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.canvas,
      appBar: AppBar(
        title: Text(widget.initialCategoryName ?? 'Campus catalog'),
      ),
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
                child: Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Loading catalog products',
                  ),
                ),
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

  Widget _buildSearch() => Container(
    color: KartColors.surface,
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
    child: TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onSubmitted: _submitSearch,
      decoration: InputDecoration(
        hintText: 'Search products',
        filled: true,
        fillColor: KartColors.subtle,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KartRadii.pill),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KartRadii.pill),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KartRadii.pill),
          borderSide: const BorderSide(color: KartColors.ink, width: 1.2),
        ),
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

  Widget _buildCategoryFilters() => Container(
    color: KartColors.surface,
    padding: const EdgeInsets.only(bottom: 10),
    height: 52,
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
        labelStyle: TextStyle(
          color: selected ? Colors.white : KartColors.ink,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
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
        Semantics(
          label: 'Sort catalog products by',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: KartColors.surface,
              borderRadius: BorderRadius.circular(KartRadii.pill),
              border: Border.all(color: KartColors.line),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<CatalogSort>(
                value: _sort,
                isDense: true,
                style: const TextStyle(
                  fontFamily: 'CampusSans',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: KartColors.ink,
                ),
                onChanged: (value) {
                  if (value != null) setState(() => _sort = value);
                },
                items: const [
                  DropdownMenuItem(
                    value: CatalogSort.name,
                    child: Text('Name'),
                  ),
                  DropdownMenuItem(
                    value: CatalogSort.price,
                    child: Text('Price'),
                  ),
                  DropdownMenuItem(
                    value: CatalogSort.availability,
                    child: Text('Availability'),
                  ),
                ],
              ),
            ),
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
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Loading more products',
                  ),
                )
              : const Text('Load more products'),
        ),
      ),
    );
  }

  Widget _buildError() {
    final isExpired = _error!.contains('session has expired');
    return KartStateView(
      icon: isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
      tone: isExpired ? KartTone.warning : KartTone.neutral,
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
          : () => _loadCatalog(reset: true),
    );
  }

  Widget _buildEmpty() => KartStateView(
    icon: Icons.search_off_rounded,
    title: 'No matching products',
    message: 'No products match this search yet.',
    actionLabel: _query.isNotEmpty || _selectedCategoryId != null
        ? 'Clear filters'
        : null,
    actionIcon: Icons.filter_alt_off_outlined,
    onAction: _query.isNotEmpty || _selectedCategoryId != null
        ? () {
            _searchController.clear();
            setState(() {
              _query = '';
              _selectedCategoryId = null;
            });
            _loadCatalog(reset: true);
          }
        : null,
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product});

  final CampusProduct product;

  @override
  Widget build(BuildContext context) {
    final inStock = product.stockQuantity > 0;
    return KartCard(
      padding: const EdgeInsets.all(10),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ProductDetailsScreen(productId: product.id),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: KartColors.subtle,
                    borderRadius: BorderRadius.circular(KartRadii.md),
                  ),
                  child: product.imageUrl == null
                      ? const Center(
                          child: Icon(
                            Icons.shopping_basket_outlined,
                            size: 40,
                            color: KartColors.muted,
                            semanticLabel: 'No product image',
                          ),
                        )
                      : Image.network(
                          product.imageUrl!,
                          fit: BoxFit.cover,
                          semanticLabel: 'Product image for ${product.name}',
                          errorBuilder: (context, error, stackTrace) =>
                              const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  semanticLabel: 'Failed to load product image',
                                ),
                              ),
                        ),
                ),
                if (!inStock)
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: KartColors.ink.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(KartRadii.pill),
                      ),
                      child: const Text(
                        'Out of stock',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            product.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${product.formattedPrice} / ${product.unit}',
            style: const TextStyle(
              color: KartColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 3),
          Semantics(
            label: inStock
                ? 'Stock status: ${product.stockQuantity} available'
                : 'Stock status: Out of stock',
            child: Text(
              inStock ? '${product.stockQuantity} available' : 'Out of stock',
              style: TextStyle(
                color: inStock ? KartColors.success : KartColors.danger,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
