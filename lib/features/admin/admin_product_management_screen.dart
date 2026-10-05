import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/admin/campus_admin_catalog.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import 'data/admin_catalog_repository.dart';

class AdminProductManagementScreen extends StatefulWidget {
  const AdminProductManagementScreen({super.key});

  @override
  State<AdminProductManagementScreen> createState() =>
      _AdminProductManagementScreenState();
}

class _AdminProductManagementScreenState
    extends State<AdminProductManagementScreen> {
  final AdminCatalogRepository _repository = AdminCatalogRepository();
  final TextEditingController _searchController = TextEditingController();
  List<CampusAdminCatalogProduct> _products = const [];
  String _filter = 'all';
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<String> _token() async =>
      (await ClerkAuth.of(context, listen: false).sessionToken()).jwt;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final products = await _repository.products(
        await _token(),
        status: _filter == 'all' ? null : _filter,
        query: _searchController.text,
      );
      if (!mounted) return;
      setState(() {
        _products = products;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load catalog management data.';
      });
      debugPrint('CampusKart admin product management failed: $error');
    }
  }

  Future<void> _reviewAction(
    CampusAdminCatalogProduct product,
    String action,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${_label(action)} ${product.name}?'),
        content: Text(
          action == 'pause'
              ? 'This listing will be unavailable to staff until it is resumed.'
              : 'This listing will become available to staff again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_label(action)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busyId = product.id);
    try {
      final updated = await _repository.reviewProduct(
        await _token(),
        product.id,
        action,
      );
      if (!mounted) return;
      setState(() {
        _busyId = null;
        if (_filter != 'all' && _filter != updated.status) {
          _products = _products.where((item) => item.id != updated.id).toList();
        } else {
          _products = [
            for (final item in _products)
              item.id == updated.id
                  ? CampusAdminCatalogProduct(
                      id: item.id,
                      name: item.name,
                      categoryName: item.categoryName,
                      supplierId: item.supplierId,
                      priceMinor: item.priceMinor,
                      unit: item.unit,
                      stockQuantity: item.stockQuantity,
                      status: updated.status,
                      isAvailable: updated.isAvailable,
                      updatedAt: DateTime.now(),
                    )
                  : item,
          ];
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Product ${_label(action).toLowerCase()}.')),
      );
    } on CampusApiException catch (error) {
      if (!mounted) return;
      setState(() => _busyId = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _showHistory(CampusAdminCatalogProduct product) async {
    try {
      final events = await _repository.productHistory(
        await _token(),
        product.id,
      );
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        builder: (context) => SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                '${product.name} history',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              if (events.isEmpty)
                const Text('No catalog change events yet.')
              else
                ...events.map(
                  (event) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history_rounded),
                    title: Text(_label(event.action)),
                    subtitle: Text(event.actorClerkUserId),
                    trailing: Text(
                      '${event.createdAt.day}/${event.createdAt.month}/${event.createdAt.year}',
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    } on CampusApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _showCategories() async {
    List<CampusAdminCategory> categories;
    try {
      categories = await _repository.categories(await _token());
    } on CampusApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _CategorySheet(
        categories: categories,
        token: _token,
        repository: _repository,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Product management'),
      backgroundColor: KartColors.surface,
      actions: [
        IconButton(
          tooltip: 'Categories',
          onPressed: _loading ? null : _showCategories,
          icon: const Icon(Icons.category_outlined),
        ),
        IconButton(
          tooltip: 'Refresh products',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading catalog management data'))
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: FilledButton.tonalIcon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(_error!),
                    ),
                  ),
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                _intro(),
                const SizedBox(height: 14),
                TextField(
                  controller: _searchController,
                  onSubmitted: (_) => _load(),
                  decoration: InputDecoration(
                    hintText: 'Search product or supplier ID',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: KartColors.muted,
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Search',
                      onPressed: _load,
                      icon: const Icon(Icons.arrow_forward_rounded),
                    ),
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
                      borderSide: const BorderSide(
                        color: KartColors.primary,
                        width: 1.2,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _filters(),
                const SizedBox(height: 14),
                if (_products.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text('No catalog products match this filter.'),
                    ),
                  )
                else
                  ..._products.map(_productCard),
              ],
            ),
          ),
  );

  Widget _intro() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KartColors.ink,
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Catalog control desk',
          style: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Inspect every listing, pause unsafe products, and manage staff-visible categories.',
          style: TextStyle(color: Colors.white70, height: 1.35),
        ),
      ],
    ),
  );

  Widget _filters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: ['all', 'pending_review', 'published', 'paused', 'draft']
          .map(
            (filter) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(_label(filter)),
                selected: filter == _filter,
                showCheckmark: false,
                onSelected: (_) {
                  setState(() => _filter = filter);
                  _load();
                },
                selectedColor: KartColors.ink,
                backgroundColor: KartColors.canvas,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                labelStyle: TextStyle(
                  color: filter == _filter ? Colors.white : KartColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          )
          .toList(growable: false),
    ),
  );

  Widget _productCard(CampusAdminCatalogProduct product) {
    final busy = _busyId == product.id;
    final action = product.status == 'published'
        ? 'pause'
        : product.status == 'paused'
        ? 'resume'
        : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KartColors.canvas,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  product.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _statusChip(product.status),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${product.formattedPrice} / ${product.unit} • ${product.stockQuantity} in stock',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '${product.categoryName} • Supplier: ${product.supplierId}',
            style: const TextStyle(color: KartColors.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: busy ? null : () => _showHistory(product),
                icon: const Icon(Icons.history_rounded),
                label: const Text('History'),
              ),
              const SizedBox(width: 10),
              if (action != null)
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: busy
                        ? null
                        : () => _reviewAction(product, action),
                    child: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Submitting product status change',
                            ),
                          )
                        : Text(_label(action)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String status) => Semantics(
    label: 'Product status: ${_label(status)}',
    child: Chip(
      label: Text(_label(status)),
      backgroundColor: _statusColor(status).withValues(alpha: 0.12),
      labelStyle: TextStyle(
        color: _statusColor(status),
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Color _statusColor(String status) => switch (status) {
    'published' => const Color(0xFF17634A),
    'pending_review' => const Color(0xFF9A6500),
    'paused' => KartColors.primary,
    _ => KartColors.muted,
  };

  String _label(String value) => value
      .split('_')
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({
    required this.categories,
    required this.token,
    required this.repository,
  });
  final List<CampusAdminCategory> categories;
  final Future<String> Function() token;
  final AdminCatalogRepository repository;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late List<CampusAdminCategory> _categories = widget.categories;

  Future<void> _addCategory() async {
    final name = TextEditingController();
    final reason = TextEditingController();
    final created = await showDialog<CampusAdminCategory>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add category'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Category name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reason,
              decoration: const InputDecoration(
                labelText: 'Audit reason',
                helperText: 'Required and recorded in audit log (min 3 chars).',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (name.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Enter a category name.')),
                );
                return;
              }
              if (reason.text.trim().length < 3) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Enter an audit reason.')),
                );
                return;
              }
              try {
                final category = await widget.repository.createCategory(
                  await widget.token(),
                  name: name.text.trim(),
                  reason: reason.text.trim(),
                );
                if (context.mounted) Navigator.pop(context, category);
              } on CampusApiException catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(error.message)));
                }
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    name.dispose();
    reason.dispose();
    if (created != null && mounted) {
      setState(() => _categories = [..._categories, created]);
    }
  }

  Future<void> _toggle(CampusAdminCategory category) async {
    final reason = TextEditingController();
    final updated = await showDialog<CampusAdminCategory>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          '${category.isActive ? 'Deactivate' : 'Activate'} ${category.name}?',
        ),
        content: TextField(
          controller: reason,
          minLines: 2,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Audit reason',
            helperText: 'Required and recorded in audit log (min 3 chars).',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (reason.text.trim().length < 3) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Enter an audit reason.')),
                );
                return;
              }
              try {
                final result = await widget.repository.setCategoryStatus(
                  await widget.token(),
                  category.id,
                  isActive: !category.isActive,
                  reason: reason.text.trim(),
                );
                if (context.mounted) Navigator.pop(context, result);
              } on CampusApiException catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(error.message)));
                }
              }
            },
            child: Text(category.isActive ? 'Deactivate' : 'Activate'),
          ),
        ],
      ),
    );
    reason.dispose();
    if (updated != null && mounted) {
      setState(
        () => _categories = [
          for (final item in _categories)
            item.id == updated.id ? updated : item,
        ],
      );
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Catalog categories',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              tooltip: 'Add category',
              onPressed: _addCategory,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        const Text(
          'Inactive categories are hidden from the staff catalog.',
          style: TextStyle(color: KartColors.muted),
        ),
        const SizedBox(height: 14),
        ..._categories.map(
          (category) => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              category.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              category.isActive ? 'Visible to staff' : 'Hidden from staff',
            ),
            value: category.isActive,
            onChanged: (_) => _toggle(category),
          ),
        ),
      ],
    ),
  );
}
