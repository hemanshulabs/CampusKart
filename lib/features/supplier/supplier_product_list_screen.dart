import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/campus_supplier_product.dart';
import '../../core/config/app_theme.dart';
import 'data/supplier_workspace_repository.dart';
import 'supplier_add_product_screen.dart';
import 'supplier_edit_product_screen.dart';

class SupplierProductListScreen extends StatefulWidget {
  const SupplierProductListScreen({super.key});

  @override
  State<SupplierProductListScreen> createState() =>
      _SupplierProductListScreenState();
}

class _SupplierProductListScreenState extends State<SupplierProductListScreen> {
  final SupplierWorkspaceRepository _repository = SupplierWorkspaceRepository();
  final TextEditingController _searchController = TextEditingController();
  List<CampusSupplierProduct> _products = const [];
  bool _loading = true;
  String? _error;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProducts());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = (await ClerkAuth.of(
        context,
        listen: false,
      ).sessionToken()).jwt;
      final products = await _repository.products(token);
      if (mounted) setState(() => _products = products);
    } on CampusApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Unable to load your product list.');
      debugPrint('CampusKart supplier products failed: $error');
    } finally {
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
        onPressed: _loading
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
            ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading supplier products'))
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
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          product.imageUrl!,
                          fit: BoxFit.cover,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _statusColor(status).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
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
        ),
        const SizedBox(height: 12),
        Text(_filter == 'All' ? 'No products yet' : 'No $_filter products'),
        const SizedBox(height: 6),
        const Text(
          'Try another filter or refresh the catalog.',
          style: TextStyle(color: KartColors.muted),
        ),
      ],
    ),
  );

  Widget _buildError() => Center(
    child: FilledButton.tonalIcon(
      onPressed: _loadProducts,
      icon: const Icon(Icons.refresh_rounded),
      label: Text(_error!),
    ),
  );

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
