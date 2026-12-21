import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/campus_supplier_product.dart';
import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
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
      backgroundColor: KartColors.canvas,
      appBar: AppBar(
        title: const Text('Your products'),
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

  Widget _buildIntro() => const KartHeroCard(
    eyebrow: 'Catalog desk',
    title: 'Keep every item ready for campus.',
    subtitle:
        'Products you submit or update go through administrator review before appearing to staff.',
    icon: Icons.inventory_2_outlined,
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

  Widget _buildProductCard(CampusSupplierProduct product) => KartCard(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    onTap: () async {
      final updated = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => SupplierEditProductScreen(product: product),
        ),
      );
      if (updated == true && mounted) _loadProducts();
    },
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 60,
          height: 60,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: KartColors.subtle,
            borderRadius: BorderRadius.circular(KartRadii.md),
          ),
          child: product.imageUrl == null
              ? const Icon(
                  Icons.inventory_2_outlined,
                  color: KartColors.muted,
                  semanticLabel: 'No product image',
                )
              : Image.network(
                  product.imageUrl!,
                  fit: BoxFit.cover,
                  semanticLabel: 'Product image for ${product.name}',
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      semanticLabel: 'Failed to load product image',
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
              const SizedBox(height: 3),
              Text(
                '${product.formattedPrice} / ${product.unit}',
                style: const TextStyle(
                  color: KartColors.muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _statusChip(product.status),
                  Text(
                    '${product.stockQuantity} in stock',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: KartColors.inkSoft,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 18),
          child: Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: KartColors.muted,
          ),
        ),
      ],
    ),
  );

  Widget _statusChip(String status) => KartStatusBadge(
    label: _label(status),
    semanticLabel: 'Product status: ${_label(status)}',
    tone: switch (status) {
      'published' => KartTone.success,
      'pending_review' => KartTone.warning,
      'paused' => KartTone.danger,
      _ => KartTone.neutral,
    },
  );

  Widget _buildEmpty() => KartStateView(
    icon: Icons.inventory_2_outlined,
    semanticLabel: 'No products found',
    title: _searchController.text.trim().isNotEmpty
        ? 'No products match your search'
        : _filter == 'All'
        ? 'No products yet'
        : 'No $_filter products',
    message: _searchController.text.trim().isNotEmpty
        ? 'Try another search or status filter.'
        : 'Try another filter or refresh the catalog.',
  );

  Widget _buildError() {
    final isExpired = _error!.contains('session has expired');
    return KartStateView(
      icon: isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
      tone: isExpired ? KartTone.warning : KartTone.neutral,
      semanticLabel: isExpired
          ? 'Session expired'
          : 'Supplier products unavailable',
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
          : _loadProducts,
    );
  }

  String _label(String status) => switch (status) {
    'pending_review' => 'Pending review',
    'published' => 'Published',
    'paused' => 'Paused',
    'draft' => 'Draft',
    _ => status,
  };
}
