import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/campus_supplier_product.dart';
import '../../core/config/app_theme.dart';
import '../auth/sign_in_screen.dart';
import 'data/supplier_workspace_repository.dart';
import 'supplier_add_product_screen.dart';
import 'supplier_edit_product_screen.dart';

class SupplierProductListScreen extends StatefulWidget {
  const SupplierProductListScreen({
    super.key,
    this.repository,
    this.sessionToken,
  });

  final SupplierWorkspaceRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<SupplierProductListScreen> createState() =>
      _SupplierProductListScreenState();
}

class _SupplierProductListScreenState extends State<SupplierProductListScreen> {
  late final SupplierWorkspaceRepository _repository;
  bool _fetching = false;
  final TextEditingController _searchController = TextEditingController();
  List<CampusSupplierProduct> _products = const [];
  bool _loading = true;
  String? _error;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? SupplierWorkspaceRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProducts());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    if (!mounted || _fetching) return;
    _fetching = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final provider = widget.sessionToken;
      final auth = provider == null
          ? ClerkAuth.of(context, listen: false)
          : null;
      final token = provider != null
          ? await provider()
          : (await auth!.sessionToken()).jwt;
      final products = await _repository.products(token);
      if (mounted) setState(() => _products = products);
    } on CampusApiException catch (error) {
      if (mounted) {
        setState(
          () => _error = switch (error.statusCode) {
            401 =>
              'Your session has expired. Sign in again to view your products.',
            403 =>
              'Supplier catalog access is unavailable. Contact the CampusKart administrator.',
            _ =>
              'Your products are temporarily unavailable. Retry when the service is ready.',
          },
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error =
              'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
        );
      }
      debugPrint('CampusKart supplier products failed: $error');
    } finally {
      _fetching = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  List<CampusSupplierProduct> get _visibleProducts {
    final query = _searchController.text.trim().toLowerCase();
    return _products
        .where((product) {
          final matchesQuery =
              query.isEmpty || product.name.toLowerCase().contains(query);
          final matchesFilter =
              _filter == 'All' || _label(product.status) == _filter;
          return matchesQuery && matchesFilter;
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final products = _visibleProducts;
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(
        title: const Text('Your products'),
        backgroundColor: KartColors.surface,
        actions: [
          IconButton(
            tooltip: 'Refresh products',
            onPressed: _loading ? null : _loadProducts,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loading || _error != null
            ? null
            : () async {
                final created = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SupplierAddProductScreen(),
                  ),
                );
                if (created == true && mounted) _loadProducts();
              },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add product'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadProducts,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading supplier products',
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
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  _buildIntro(),
                  const SizedBox(height: 16),
                  _buildSearch(),
                  const SizedBox(height: 12),
                  _buildFilters(),
                  const SizedBox(height: 16),
                  if (products.isEmpty)
                    _buildEmpty()
                  else
                    ...products.map(_buildProductCard),
                ],
              ),
      ),
    );
  }

  Widget _buildIntro() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KartColors.ink,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Catalog desk',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              SizedBox(height: 4),
              Text(
                'Keep every item ready for campus.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: KartColors.primary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.inventory_2_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
      ],
    ),
  );

  Widget _buildSearch() => TextField(
    controller: _searchController,
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search_rounded, color: KartColors.muted),
      hintText: 'Search your products',
      fillColor: KartColors.canvas,
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KartColors.primary, width: 1.2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    ),
  );

  Widget _buildFilters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: ['All', 'Draft', 'Pending review', 'Published', 'Paused'].map((
        filter,
      ) {
        final selected = _filter == filter;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(filter),
            selected: selected,
            showCheckmark: false,
            onSelected: (_) => setState(() => _filter = filter),
            selectedColor: KartColors.ink,
            backgroundColor: KartColors.canvas,
            side: BorderSide.none,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            labelStyle: TextStyle(
              color: selected ? Colors.white : KartColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        );
      }).toList(),
    ),
  );

  Widget _buildProductCard(CampusSupplierProduct product) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: KartColors.canvas,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          final updated = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (_) => SupplierEditProductScreen(product: product),
            ),
          );
          if (updated == true && mounted) _loadProducts();
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: KartColors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: product.imageUrl == null
                    ? const Icon(
                        Icons.inventory_2_outlined,
                        color: KartColors.muted,
                        semanticLabel: 'No product image',
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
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
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${product.formattedPrice} / ${product.unit}',
                      style: const TextStyle(
                        color: KartColors.muted,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _statusChip(product.status),
                        const SizedBox(width: 8),
                        Text(
                          '${product.stockQuantity} in stock',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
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
      ),
    ),
  );

  Widget _statusChip(String status) => Semantics(
    label: 'Product status: ${_label(status)}',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _statusColor(status).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        _label(status),
        style: TextStyle(
          color: _statusColor(status),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );

  Widget _buildEmpty() => Padding(
    padding: const EdgeInsets.only(top: 60),
    child: Column(
      children: [
        const Icon(
          Icons.inventory_2_outlined,
          size: 64,
          color: KartColors.muted,
          semanticLabel: 'No products found',
        ),
        const SizedBox(height: 12),
        Text(
          _searchController.text.trim().isNotEmpty
              ? 'No products match your search'
              : _filter == 'All'
              ? 'No products yet'
              : 'No $_filter products',
        ),
        const SizedBox(height: 6),
        Text(
          _searchController.text.trim().isNotEmpty
              ? 'Try another search or status filter.'
              : 'Try another filter or refresh the catalog.',
          style: const TextStyle(color: KartColors.muted),
        ),
      ],
    ),
  );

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
                  : 'Supplier products unavailable',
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
                  : _loadProducts,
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

  String _label(String status) => switch (status) {
    'pending_review' => 'Pending review',
    'published' => 'Published',
    'paused' => 'Paused',
    'draft' => 'Draft',
    _ => status,
  };

  Color _statusColor(String status) => switch (status) {
    'published' => const Color(0xFF17634A),
    'pending_review' => const Color(0xFF9A6500),
    'paused' => KartColors.primary,
    _ => KartColors.muted,
  };
}
