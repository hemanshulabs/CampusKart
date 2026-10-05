import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import 'admin_catalog_review_screen.dart';
import 'admin_account_management_screen.dart';
import 'admin_supplier_management_screen.dart';
import 'admin_product_management_screen.dart';
import 'admin_order_management_screen.dart';
import 'admin_payment_reconciliation_screen.dart';
import 'admin_audit_log_screen.dart';

class AdminOrderOversightScreen extends StatefulWidget {
  const AdminOrderOversightScreen({super.key});

  @override
  State<AdminOrderOversightScreen> createState() =>
      _AdminOrderOversightScreenState();
}

class _AdminOrderOversightScreenState extends State<AdminOrderOversightScreen> {
  final CampusApiClient _apiClient = CampusApiClient();
  List<CampusOrder> _orders = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrders());
  }

  Future<String> _token() async =>
      (await ClerkAuth.of(context, listen: false).sessionToken()).jwt;

  Future<void> _loadOrders() async {
    try {
      final orders = await _apiClient.getOrders(await _token());
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load order oversight data.';
      });
      debugPrint('CampusKart admin orders failed: $error');
    }
  }

  Future<void> _advance(CampusOrder order) async {
    final next = switch (order.status) {
      'placed' => 'accepted',
      'accepted' => 'preparing',
      'preparing' => 'ready',
      'ready' => 'completed',
      _ => null,
    };
    if (next == null) return;
    try {
      final updated = await _apiClient.updateOrderStatus(
        await _token(),
        order.id,
        next,
        reason: 'Administrator fulfillment update',
      );
      if (mounted) {
        setState(
          () => _orders = [
            for (final item in _orders) item.id == updated.id ? updated : item,
          ],
        );
      }
    } on CampusApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Order oversight'),
      backgroundColor: KartColors.surface,
      actions: [
        IconButton(
          tooltip: 'Audit log',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AdminAuditLogScreen()),
          ),
          icon: const Icon(Icons.history_rounded),
        ),
        IconButton(
          tooltip: 'Payment reconciliation',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AdminPaymentReconciliationScreen(),
            ),
          ),
          icon: const Icon(Icons.payments_outlined),
        ),
        IconButton(
          tooltip: 'Order management',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AdminOrderManagementScreen(),
            ),
          ),
          icon: const Icon(Icons.tune_rounded),
        ),
        IconButton(
          tooltip: 'Product management',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AdminProductManagementScreen(),
            ),
          ),
          icon: const Icon(Icons.inventory_2_outlined),
        ),
        IconButton(
          tooltip: 'Supplier approvals',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AdminSupplierManagementScreen(),
            ),
          ),
          icon: const Icon(Icons.store_mall_directory_outlined),
        ),
        IconButton(
          tooltip: 'Account access',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AdminAccountManagementScreen(),
            ),
          ),
          icon: const Icon(Icons.manage_accounts_outlined),
        ),
        IconButton(
          tooltip: 'Catalog review',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AdminCatalogReviewScreen()),
          ),
          icon: const Icon(Icons.fact_check_outlined),
        ),
        IconButton(
          onPressed: _loadOrders,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: FilledButton.tonalIcon(
              onPressed: () {
                setState(() => _loading = true);
                _loadOrders();
              },
              icon: const Icon(Icons.refresh_rounded),
              label: Text(_error!),
            ),
          )
        : _orders.isEmpty
        ? const Center(child: Text('No orders to oversee.'))
        : RefreshIndicator(
            onRefresh: _loadOrders,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _orders.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _card(_orders[index]),
            ),
          ),
  );

  Widget _card(CampusOrder order) {
    final canAdvance = const [
      'placed',
      'accepted',
      'preparing',
      'ready',
    ].contains(order.status);
    return Container(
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
                  order.orderReference,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              _chip(order.status),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${order.pickupLocation} • ${order.formattedTotal}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          if (canAdvance)
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: () => _advance(order),
                child: Text('Move to ${_nextLabel(order.status)}'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(String status) => Chip(
    label: Text(_label(status)),
    backgroundColor: const Color(0xFFE8F3EF),
    labelStyle: const TextStyle(
      color: Color(0xFF17634A),
      fontWeight: FontWeight.w700,
    ),
  );
  String _label(String status) => status[0].toUpperCase() + status.substring(1);
  String _nextLabel(String status) => switch (status) {
    'placed' => 'accepted',
    'accepted' => 'preparing',
    'preparing' => 'ready',
    'ready' => 'completed',
    _ => status,
  };
}
