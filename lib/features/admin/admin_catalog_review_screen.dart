import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/campus_catalog_review_product.dart';
import '../../core/config/app_theme.dart';
import 'data/admin_catalog_repository.dart';
import '../auth/sign_in_screen.dart';

class AdminCatalogReviewScreen extends StatefulWidget {
  const AdminCatalogReviewScreen({
    super.key,
    this.repository,
    this.sessionToken,
  });

  final AdminCatalogRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<AdminCatalogReviewScreen> createState() =>
      _AdminCatalogReviewScreenState();
}

class _AdminCatalogReviewScreenState extends State<AdminCatalogReviewScreen> {
  late final AdminCatalogRepository _repository;
  bool _fetching = false;
  bool _reviewing = false;
  List<CampusCatalogReviewProduct> _products = const [];
  bool _loading = true;
  String? _error;
  String? _busyProductId;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AdminCatalogRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadQueue());
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _loadQueue() async {
    if (!mounted || _fetching || _reviewing) return;
    _fetching = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final products = await _repository.reviewQueue(await _token());
      if (!mounted) return;
      setState(() {
        _products = products;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is CampusApiException
            ? switch (error.statusCode) {
                401 =>
                  'Your session has expired. Sign in again to review the catalog.',
                403 =>
                  'Catalog review access is unavailable. Contact the CampusKart administrator.',
                _ =>
                  'Catalog review is temporarily unavailable. Retry when the service is ready.',
              }
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart admin catalog review failed: $error');
    } finally {
      _fetching = false;
    }
  }

  Future<void> _review(
    CampusCatalogReviewProduct product,
    String action,
  ) async {
    if (_reviewing || _loading || _error != null) return;
    setState(() => _reviewing = true);
    try {
      final confirmed = await _confirmAction(product, action);
      if (!confirmed || !mounted) return;
      setState(() => _busyProductId = product.id);
      await _repository.reviewProduct(await _token(), product.id, action);
      if (!mounted) return;
      setState(() {
        _products = [
          for (final item in _products)
            if (item.id != product.id) item,
        ];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'approve' ? 'Product approved.' : 'Product rejected.',
          ),
        ),
      );
    } on CampusApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      debugPrint('CampusKart catalog review submission failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to confirm the review decision. Reconnect and refresh the queue before trying again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _reviewing = false;
          _busyProductId = null;
        });
      }
    }
  }

  Future<bool> _confirmAction(
    CampusCatalogReviewProduct product,
    String action,
  ) async {
    final destructive = action == 'reject';
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${_label(action)} product?'),
        content: Text(
          destructive
              ? 'Reject ${product.name} and remove it from the pending review queue?'
              : 'Publish ${product.name} so approved staff can see it when available?',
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
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Catalog review'),
      backgroundColor: KartColors.surface,
      actions: [
        IconButton(
          tooltip: 'Refresh review queue',
          onPressed: _loading || _reviewing ? null : _loadQueue,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _loadQueue,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading catalog review queue',
              ),
            )
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(hasScrollBody: false, child: _errorState()),
              ],
            )
          : _products.isEmpty
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(
                        Icons.task_alt_rounded,
                        size: 54,
                        color: KartColors.muted,
                      ),
                      SizedBox(height: 12),
                      Text('No products are waiting for review.'),
                    ],
                  ),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              itemCount: _products.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _productCard(_products[index]),
            ),
    ),
  );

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
                  : _loadQueue,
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

  Widget _productCard(CampusCatalogReviewProduct product) {
    final busy = _busyProductId == product.id;
    return Container(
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
            '${product.formattedPrice} / ${product.unit}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            'Supplier: ${product.supplierId}  •  Stock: ${product.stockQuantity}',
            style: const TextStyle(color: KartColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: OutlinedButton(
                    onPressed: _reviewing
                        ? null
                        : () => _review(product, 'reject'),
                    child: const Text(
                      'Reject',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: FilledButton(
                    onPressed: _reviewing
                        ? null
                        : () => _review(product, 'approve'),
                    child: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Submitting review decision',
                            ),
                          )
                        : const Text(
                            'Approve',
                            style: TextStyle(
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
    label: 'Review status: ${_label(status)}',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        _label(status),
        style: const TextStyle(
          color: Color(0xFF8A5A00),
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    ),
  );

  String _label(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
}
