import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_category.dart';
import '../../core/catalog/campus_supplier_product.dart';
import '../../core/config/app_theme.dart';

class SupplierEditProductScreen extends StatefulWidget {
  const SupplierEditProductScreen({super.key, required this.product});

  final CampusSupplierProduct product;

  @override
  State<SupplierEditProductScreen> createState() =>
      _SupplierEditProductScreenState();
}

class _SupplierEditProductScreenState extends State<SupplierEditProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _apiClient = CampusApiClient();
  late final _name = TextEditingController(text: widget.product.name);
  late final _price = TextEditingController(
    text: (widget.product.priceMinor / 100).toStringAsFixed(2),
  );
  late final _unit = TextEditingController(text: widget.product.unit);
  late final _stock = TextEditingController(
    text: '${widget.product.stockQuantity}',
  );
  final _description = TextEditingController();
  final _imageUrl = TextEditingController();
  List<CatalogCategory> _categories = const [];
  String? _categoryId;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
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

  Future<void> _loadCategories() async {
    try {
      final token = (await ClerkAuth.of(
        context,
        listen: false,
      ).sessionToken()).jwt;
      final categories = await _apiClient.getCategories(token);
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _categoryId =
            categories.any((item) => item.id == widget.product.categoryId)
            ? widget.product.categoryId
            : categories.isEmpty
            ? null
            : categories.first.id;
        _loading = false;
      });
    } on CampusApiException catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.message;
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _categoryId == null) return;
    setState(() => _saving = true);
    try {
      final token = (await ClerkAuth.of(
        context,
        listen: false,
      ).sessionToken()).jwt;
      await _apiClient.updateSupplierProduct(
        token,
        widget.product.id,
        name: _name.text.trim(),
        categoryId: _categoryId!,
        priceMinor: _parsePriceMinor(_price.text)!,
        unit: _unit.text.trim(),
        stockQuantity: int.parse(_stock.text.trim()),
        description: _description.text,
        imageUrl: _imageUrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product updated and sent for review.')),
      );
      Navigator.pop(context, true);
    } on CampusApiException catch (error) {
      if (mounted) _showError(error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  int? _parsePriceMinor(String value) {
    final normalized = value.trim();
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized)) return null;
    final parts = normalized.split('.');
    return int.parse(parts.first) * 100 +
        int.parse((parts.length == 1 ? '00' : parts[1].padRight(2, '0')));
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
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: FilledButton.tonalIcon(
              onPressed: _loadCategories,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(_error!),
            ),
          )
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
                            _parsePriceMinor(value ?? '') == null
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
}
