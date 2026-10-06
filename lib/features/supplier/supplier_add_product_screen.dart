import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_category.dart';
import '../../core/config/app_theme.dart';
import '../auth/sign_in_screen.dart';
import 'data/supplier_workspace_repository.dart';
import 'domain/supplier_workflow.dart';

class SupplierAddProductScreen extends StatefulWidget {
  const SupplierAddProductScreen({
    super.key,
    this.repository,
    this.sessionToken,
  });

  final SupplierWorkspaceRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<SupplierAddProductScreen> createState() =>
      _SupplierAddProductScreenState();
}

class _SupplierAddProductScreenState extends State<SupplierAddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  late final SupplierWorkspaceRepository _repository;
  bool _fetchingCategories = false;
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
    _repository = widget.repository ?? SupplierWorkspaceRepository();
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

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _loadCategories() async {
    if (!mounted || _fetchingCategories || _saving) return;
    _fetchingCategories = true;
    setState(() {
      _loadingCategories = true;
      _categoryError = null;
    });
    try {
      final categories = await _repository.categories(await _token());
      if (!mounted) return;
      setState(() {
        _categories = categories;
        if (!categories.any((category) => category.id == _categoryId)) {
          _categoryId = categories.isEmpty ? null : categories.first.id;
        }
        _categoryError = categories.isEmpty
            ? 'No product categories are available. Ask the CampusKart administrator to add a category, then retry.'
            : null;
        _loadingCategories = false;
      });
    } on CampusApiException catch (error) {
      if (mounted) {
        setState(() {
          _loadingCategories = false;
          _categoryError = switch (error.statusCode) {
            401 =>
              'Your session has expired. Sign in again to load product categories.',
            403 =>
              'Supplier catalog access is unavailable. Contact the CampusKart administrator.',
            _ =>
              'Product categories are temporarily unavailable. Retry when the service is ready.',
          };
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadingCategories = false;
          _categoryError =
              'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
        });
      }
      debugPrint('CampusKart supplier categories failed: $error');
    } finally {
      _fetchingCategories = false;
    }
  }

  Future<void> _save() async {
    if (_saving || _loadingCategories || _categoryError != null) return;
    if (!_formKey.currentState!.validate() || _categoryId == null) return;
    setState(() => _saving = true);
    try {
      await _repository.createProduct(
        await _token(),
        SupplierProductDraft(
          name: _nameController.text.trim(),
          categoryId: _categoryId!,
          priceMinor: parseSupplierPriceMinor(_priceController.text)!,
          unit: _unitController.text.trim(),
          stockQuantity: int.parse(_stockController.text.trim()),
          description: _descriptionController.text,
          imageUrl: _imageUrlController.text,
        ),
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
      if (mounted) {
        _showError(
          'Unable to confirm product submission. Your form is kept. Check your catalog before submitting again.',
        );
      }
      debugPrint('CampusKart supplier product creation failed: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
              ? const LinearProgressIndicator(
                  semanticsLabel: 'Loading categories',
                )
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
                  validator: (value) =>
                      parseSupplierPriceMinor(value ?? '') == null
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4E5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: Color(0xFF9A6500),
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'New products are saved as Pending review. An administrator must approve the listing before staff can buy it.',
                    style: TextStyle(color: Color(0xFF795000), fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed:
                  _saving ||
                      _loadingCategories ||
                      _categoryError != null ||
                      _categoryId == null
                  ? null
                  : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                        semanticsLabel: 'Submitting product',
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

  Widget _buildCategoryError() {
    final isExpired = _categoryError!.contains('session has expired');
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: KartColors.canvas,
        borderRadius: BorderRadius.circular(16),
      ),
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
            _categoryError!,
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
            icon: Icon(isExpired ? Icons.login_rounded : Icons.refresh_rounded),
            label: Text(isExpired ? 'Sign in' : 'Retry'),
          ),
        ],
      ),
    );
  }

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
