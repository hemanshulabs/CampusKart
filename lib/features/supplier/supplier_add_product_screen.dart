import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_category.dart';
import '../../core/config/app_theme.dart';

class SupplierAddProductScreen extends StatefulWidget {
  const SupplierAddProductScreen({super.key});

  @override
  State<SupplierAddProductScreen> createState() =>
      _SupplierAddProductScreenState();
}

class _SupplierAddProductScreenState extends State<SupplierAddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _apiClient = CampusApiClient();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _unitController = TextEditingController(text: 'piece');
  final _stockController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _imageUrlController = TextEditingController();
  List<CatalogCategory> _categories = const [];
  String? _categoryId;
  bool _loadingCategories = true;
  bool _saving = false;
  String? _categoryError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCategories());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _unitController.dispose();
    _stockController.dispose();
    _descriptionController.dispose();
    _imageUrlController.dispose();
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
        _categoryId = categories.isEmpty ? null : categories.first.id;
        _loadingCategories = false;
      });
    } on CampusApiException catch (error) {
      if (mounted) {
        setState(() {
          _loadingCategories = false;
          _categoryError = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadingCategories = false;
          _categoryError = 'Unable to load product categories.';
        });
      }
      debugPrint('CampusKart supplier categories failed: $error');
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
      await _apiClient.createSupplierProduct(
        token,
        name: _nameController.text.trim(),
        categoryId: _categoryId!,
        priceMinor: _parsePriceMinor(_priceController.text)!,
        unit: _unitController.text.trim(),
        stockQuantity: int.parse(_stockController.text.trim()),
        description: _descriptionController.text,
        imageUrl: _imageUrlController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Product submitted for administrator review.'),
        ),
      );
      Navigator.pop(context, true);
    } on CampusApiException catch (error) {
      if (mounted) _showError(error.message);
    } catch (error) {
      if (mounted) _showError('Unable to save this product.');
      debugPrint('CampusKart supplier product creation failed: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  int? _parsePriceMinor(String value) {
    final normalized = value.trim();
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized)) return null;
    final parts = normalized.split('.');
    final whole = int.parse(parts.first);
    final fraction = parts.length == 1 ? '00' : parts[1].padRight(2, '0');
    return whole * 100 + int.parse(fraction);
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Add product'),
      backgroundColor: KartColors.surface,
    ),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _buildIntro(),
          const SizedBox(height: 20),
          _field(
            _nameController,
            'Product name',
            'e.g. Fresh tomatoes',
            Icons.label_outline_rounded,
          ),
          const SizedBox(height: 12),
          _loadingCategories
              ? const LinearProgressIndicator()
              : _categoryError != null
              ? _buildCategoryError()
              : DropdownButtonFormField<String>(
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
                  _priceController,
                  'Price (₹)',
                  '0.00',
                  Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) => _parsePriceMinor(value ?? '') == null
                      ? 'Enter a valid price'
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _field(
                  _unitController,
                  'Unit',
                  'piece / kg / pack',
                  Icons.straighten_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _field(
            _stockController,
            'Opening stock',
            '0',
            Icons.inventory_2_outlined,
            keyboardType: TextInputType.number,
            validator: (value) {
              final stock = int.tryParse(value?.trim() ?? '');
              return stock == null || stock < 0 ? 'Enter 0 or more' : null;
            },
          ),
          const SizedBox(height: 12),
          _field(
            _descriptionController,
            'Description (optional)',
            'Short product description',
            Icons.notes_rounded,
            maxLines: 3,
            requiredField: false,
          ),
          const SizedBox(height: 12),
          _field(
            _imageUrlController,
            'Approved image URL (optional)',
            'https://...',
            Icons.image_outlined,
            requiredField: false,
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4E5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: Color(0xFF9A6500)),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'New products are saved as Pending review. An administrator must approve the listing before staff can buy it.',
                    style: TextStyle(color: Color(0xFF795000)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _saving || _loadingCategories || _categoryError != null
                  ? null
                  : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(_saving ? 'Submitting…' : 'Submit for review'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildIntro() => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Add to your catalog',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
      ),
      SizedBox(height: 6),
      Text(
        'Give the campus team a clear, accurate listing to review.',
        style: TextStyle(color: KartColors.muted),
      ),
    ],
  );

  Widget _buildCategoryError() => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.error_outline, color: KartColors.primary),
    title: Text(_categoryError!),
    trailing: IconButton(
      onPressed: _loadCategories,
      icon: const Icon(Icons.refresh_rounded),
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label,
    String hint,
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
                  ? 'Enter $label'.toLowerCase()
                  : null
            : null),
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
    ),
  );
}
