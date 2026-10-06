import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/admin/campus_admin_catalog.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/catalog/catalog_category_icon.dart';
import 'data/admin_catalog_repository.dart';
import '../auth/sign_in_screen.dart';
import 'widgets/admin_audited_action_dialog.dart';

class AdminProductManagementScreen extends StatefulWidget {
  const AdminProductManagementScreen({
    super.key,
    this.repository,
    this.sessionToken,
  });
  final AdminCatalogRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<AdminProductManagementScreen> createState() =>
      _AdminProductManagementScreenState();
}

class _AdminProductManagementScreenState
    extends State<AdminProductManagementScreen> {
  late final AdminCatalogRepository _repository;
  bool _fetching = false;
  bool _working = false;
  final TextEditingController _searchController = TextEditingController();
  List<CampusAdminCatalogProduct> _products = const [];
  String _filter = 'all';
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AdminCatalogRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    if (widget.sessionToken != null) return widget.sessionToken!();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _load() async {
    if (!mounted || _fetching || _working) return;
    _fetching = true;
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
        _error = adminLoadFailureMessage(error, 'Catalog management');
      });
      debugPrint('CampusKart admin product management failed: $error');
    } finally {
      _fetching = false;
    }
  }

  Future<void> _reviewAction(
    CampusAdminCatalogProduct product,
    String action,
  ) async {
    if (_working || _loading || _error != null) return;
    setState(() => _working = true);
    try {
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
        SnackBar(
          content: Text(
            action == 'pause' ? 'Product paused.' : 'Product resumed.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is CampusApiException
                ? error.message
                : 'Unable to confirm the product change. Refresh before retrying.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
          _busyId = null;
        });
      }
    }
  }

  Future<void> _showHistory(CampusAdminCatalogProduct product) async {
    if (_working || _loading) return;
    setState(() => _working = true);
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
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(adminLoadFailureMessage(error, 'Product history')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _showCategories() async {
    if (_working || _loading || _error != null) return;
    setState(() => _working = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        builder: (_) => _CategorySheet(token: _token, repository: _repository),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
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
          onPressed: _loading || _working ? null : _showCategories,
          icon: const Icon(Icons.category_outlined),
        ),
        IconButton(
          tooltip: 'Refresh products',
          onPressed: _loading || _working ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading catalog management data',
              ),
            )
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(hasScrollBody: false, child: _errorState()),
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
                      onPressed: _working ? null : _load,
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
                onSelected: _working
                    ? null
                    : (_) {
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
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _statusChip(product.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${product.formattedPrice} / ${product.unit} • ${product.stockQuantity} in stock',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            '${product.categoryName} • Supplier: ${product.supplierId}',
            style: const TextStyle(color: KartColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              SizedBox(
                height: 36,
                child: OutlinedButton.icon(
                  onPressed: _working ? null : () => _showHistory(product),
                  icon: const Icon(Icons.history_rounded, size: 16),
                  label: const Text(
                    'History',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (action != null)
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: FilledButton.tonal(
                      onPressed: _working
                          ? null
                          : () => _reviewAction(product, action),
                      child: busy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel:
                                    'Submitting product status change',
                              ),
                            )
                          : Text(
                              _label(action),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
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
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    ),
  );

  Color _statusColor(String status) => switch (status) {
    'published' => const Color(0xFF17634A),
    'pending_review' => const Color(0xFF9A6500),
    'paused' => KartColors.primary,
    _ => KartColors.muted,
  };

  Widget _errorState() {
    final isExpired = _error?.contains('session has expired') == true;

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
            ),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: isExpired
                  ? () async {
                      try {
                        await ClerkAuth.of(context, listen: false).signOut();
                        if (!mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const SignInScreen(),
                          ),
                          (route) => false,
                        );
                      } catch (error) {
                        debugPrint('CampusKart session cleanup failed: $error');
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Unable to sign out. Please try again.',
                              ),
                            ),
                          );
                        }
                      }
                    }
                  : _load,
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
  const _CategorySheet({required this.token, required this.repository});
  final Future<String> Function() token;
  final AdminCatalogRepository repository;
  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  List<CampusAdminCategory> _categories = [];
  bool _loading = true;
  bool _working = false;
  bool _fetching = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted || _fetching || _working) return;
    _fetching = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final categories = await widget.repository.categories(
        await widget.token(),
      );
      if (mounted) {
        setState(() {
          _categories = categories;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = adminLoadFailureMessage(error, 'Category management');
          _loading = false;
        });
      }
    } finally {
      _fetching = false;
    }
  }

  Future<void> _edit([CampusAdminCategory? category]) async {
    if (_loading || _working || _error != null) return;
    setState(() => _working = true);
    try {
      final updated = await showDialog<CampusAdminCategory>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AdminAuditedActionDialog<CampusAdminCategory>(
          title: category == null
              ? 'Add category'
              : '${category.isActive ? 'Deactivate' : 'Activate'} ${category.name}?',
          actionLabel: category == null
              ? 'Add'
              : category.isActive
              ? 'Deactivate'
              : 'Activate',
          nameLabel: category == null ? 'Category name' : null,
          submit: (name, reason) async {
            final token = await widget.token();
            return category == null
                ? widget.repository.createCategory(
                    token,
                    name: name,
                    reason: reason,
                  )
                : widget.repository.setCategoryStatus(
                    token,
                    category.id,
                    isActive: !category.isActive,
                    reason: reason,
                  );
          },
        ),
      );
      if (updated != null && mounted) {
        setState(() {
          _categories = category == null
              ? [..._categories, updated]
              : [
                  for (final item in _categories)
                    item.id == updated.id ? updated : item,
                ];
        });
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_working,
    child: SafeArea(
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
                onPressed: _loading || _working || _error != null
                    ? null
                    : () => _edit(),
                icon: const Icon(Icons.add_rounded),
              ),
              IconButton(
                tooltip: 'Close categories',
                onPressed: _working ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const Text('Inactive categories are hidden from the staff catalog.'),
          if (_loading)
            const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading categories',
              ),
            )
          else if (_error != null) ...[
            Text(_error!),
            FilledButton.tonal(
              onPressed: _load,
              child: const Text('Retry categories'),
            ),
          ] else ...[
            if (_categories.isEmpty)
              const Text('No categories yet. Add the first category.'),
            ..._categories.map(
              (category) => SwitchListTile(
                secondary: catalogCategoryIconView(category.name, size: 26),
                title: Text(category.name),
                subtitle: Text(
                  category.isActive ? 'Visible to staff' : 'Hidden from staff',
                ),
                value: category.isActive,
                onChanged: _working ? null : (_) => _edit(category),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
