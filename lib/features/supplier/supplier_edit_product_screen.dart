import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/campus_supplier_product.dart';
import '../../core/catalog/catalog_category.dart';
import '../../core/config/app_theme.dart';
import '../auth/sign_in_screen.dart';
import 'data/supplier_workspace_repository.dart';
import 'domain/supplier_workflow.dart';

class SupplierEditProductScreen extends StatefulWidget {
  const SupplierEditProductScreen({
    super.key,
    required this.product,
    this.repository,
    this.sessionToken,
  });

  final CampusSupplierProduct product;
  final SupplierWorkspaceRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<SupplierEditProductScreen> createState() =>
      _SupplierEditProductScreenState();
}

class _SupplierEditProductScreenState extends State<SupplierEditProductScreen> {
  final _formKey = GlobalKey<FormState>();
  late final SupplierWorkspaceRepository _repository;
  bool _fetching = false;
  late final _name = TextEditingController(text: widget.product.name);
  late final _price = TextEditingController(
    text: (widget.product.priceMinor / 100).toStringAsFixed(2),
  );
  late final _unit = TextEditingController(text: widget.product.unit);
  late final _stock = TextEditingController(
    text: '${widget.product.stockQuantity}',
  );
  late final _description = TextEditingController(
    text: widget.product.description,
  );
  late final _imageUrl = TextEditingController(text: widget.product.imageUrl);
  List<CatalogCategory> _categories = const [];
  String? _categoryId;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? SupplierWorkspaceRepository();
    _categoryId = widget.product.categoryId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCategories());
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _unit.dispose();
    _stock.dispose();
    _description.dispose();
    _imageUrl.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _loadCategories() async {
    if (!mounted || _fetching || _saving) return;
    _fetching = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final categories = await _repository.categories(await _token());
      if (!mounted) return;
      setState(() {
        _categories = categories;
        if (!categories.any((item) => item.id == _categoryId)) {
          _categoryId = null;
        }
        _error = categories.isEmpty
            ? 'No product categories are available. Ask the CampusKart administrator to add a category, then retry.'
            : null;
        _loading = false;
      });
    } on CampusApiException catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = switch (error.statusCode) {
            401 =>
              'Your session has expired. Sign in again to edit this product.',
            403 =>
              'Supplier catalog access is unavailable. Contact the CampusKart administrator.',
            _ =>
              'Product categories are temporarily unavailable. Retry when the service is ready.',
          };
        });
      }
    } catch (error) {
      debugPrint('CampusKart edit categories failed: $error');
      if (mounted) {
        setState(() {
          _loading = false;
          _error =
              'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
        });
      }
    } finally {
      _fetching = false;
    }
  }

  Future<void> _save() async {
    if (_saving || _loading || _error != null) return;
    if (!_formKey.currentState!.validate() || _categoryId == null) return;
    setState(() => _saving = true);
    try {
      await _repository.updateProduct(
        await _token(),
        widget.product.id,
        SupplierProductDraft(
          name: _name.text.trim(),
          categoryId: _categoryId!,
          priceMinor: parseSupplierPriceMinor(_price.text)!,
          unit: _unit.text.trim(),
          stockQuantity: int.parse(_stock.text.trim()),
          description: _description.text,
          imageUrl: _imageUrl.text,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product updated and sent for review.')),
      );
      Navigator.pop(context, true);
    } on CampusApiException catch (error) {
      if (mounted) _showError(error.message);
    } catch (error) {
      debugPrint('CampusKart supplier product update failed: $error');
      if (mounted) {
        _showError(
          'Unable to confirm product changes. Your edits are kept. Check your catalog before saving again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Edit product'),
      backgroundColor: KartColors.surface,
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Loading product details',
            ),
          )
        : _error != null
        ? _buildError()
        : Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Text(
                  widget.product.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Update catalog details or stock. Catalog changes return to administrator review.',
                  style: TextStyle(color: KartColors.muted),
                ),
                const SizedBox(height: 20),
                _field(_name, 'Product name', Icons.label_outline_rounded),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: _categories
                      .map(
                        (category) => DropdownMenuItem(
                          value: category.id,
                          child: Text(category.name),
                        ),
                      )
                      .toList(),
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _categoryId = value),
                  validator: (value) =>
                      value == null ? 'Choose a category' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        _price,
                        'Price (₹)',
                        Icons.payments_outlined,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (value) =>
                            parseSupplierPriceMinor(value ?? '') == null
                            ? 'Enter a valid price'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _field(_unit, 'Unit', Icons.straighten_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _field(
                  _stock,
                  'Stock quantity',
                  Icons.inventory_2_outlined,
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    final stock = int.tryParse(value?.trim() ?? '');
                    return stock == null || stock < 0
                        ? 'Enter 0 or more'
                        : null;
                  },
                ),
                const SizedBox(height: 12),
                _field(
                  _description,
                  'Description',
                  Icons.notes_rounded,
                  maxLines: 3,
                  requiredField: false,
                ),
                const SizedBox(height: 12),
                _field(
                  _imageUrl,
                  'Approved image URL',
                  Icons.image_outlined,
                  requiredField: false,
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                              semanticsLabel: 'Saving product',
                            ),
                          )
                        : const Icon(Icons.save_rounded),
                    label: Text(_saving ? 'Saving…' : 'Save changes'),
                  ),
                ),
              ],
            ),
          ),
  );

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    TextInputType? keyboardType,
    int maxLines = 1,
    bool requiredField = true,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: controller,
    enabled: !_saving,
    keyboardType: keyboardType,
    maxLines: maxLines,
    validator:
        validator ??
        (requiredField
            ? (value) => value == null || value.trim().isEmpty
                  ? 'Enter ${label.toLowerCase()}'
                  : null
            : null),
    decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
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
                  : 'Categories unavailable',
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
                  : _loadCategories,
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
}
