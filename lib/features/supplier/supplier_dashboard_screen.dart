import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import 'data/supplier_workspace_repository.dart';
import 'domain/supplier_workflow.dart';
import 'supplier_order_details_screen.dart';
import 'supplier_product_list_screen.dart';
import 'supplier_profile_screen.dart';

class SupplierDashboardScreen extends StatefulWidget {
  const SupplierDashboardScreen({super.key});

  @override
  State<SupplierDashboardScreen> createState() =>
      _SupplierDashboardScreenState();
}

class _SupplierDashboardScreenState extends State<SupplierDashboardScreen> {
  final SupplierWorkspaceRepository _repository = SupplierWorkspaceRepository();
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
      final orders = await _repository.assignedOrders(await _token());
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
        _error = 'Unable to load assigned orders.';
      });
      debugPrint('CampusKart supplier orders failed: $error');
    }
  }

  String? _advancingOrderId;

  Future<void> _advance(CampusOrder order) async {
    if (nextSupplierOrderStatus(order.status) == null || _advancingOrderId != null) return;
    setState(() => _advancingOrderId = order.id);
    try {
      final updated = await _repository.advanceOrder(await _token(), order);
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
    } finally {
      if (mounted) setState(() => _advancingOrderId = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Supplier orders'),
      backgroundColor: KartColors.surface,
      actions: [
        IconButton(
          tooltip: 'Products',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const SupplierProductListScreen(),
            ),
          ),
          icon: const Icon(Icons.inventory_2_outlined),
        ),
        IconButton(
          onPressed: _loadOrders,
          icon: const Icon(Icons.refresh_rounded),
        ),
        IconButton(
          tooltip: 'Supplier profile',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SupplierProfileScreen()),
          ),
          icon: const Icon(Icons.account_circle_outlined),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _loadOrders,
      child: _loading
          ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading assigned orders'))
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        setState(() => _loading = true);
                        _loadOrders();
                      },
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(_error!),
                    ),
                  ),
                ),
              ],
            )
          : _orders.isEmpty
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: const Center(child: Text('No assigned orders yet.')),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: _orders.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _orderCard(_orders[index]),
            ),
    ),
  );

  Widget _orderCard(CampusOrder order) {
    final next = order.status == 'accepted'
        ? 'preparing'
        : order.status == 'preparing'
        ? 'ready'
        : null;
    return Material(
      color: KartColors.canvas,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SupplierOrderDetailsScreen(orderId: order.id),
            ),
          );
          if (mounted) _loadOrders();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                'Pickup: ${order.pickupLocation} • ${order.pickupWindow}',
                style: const TextStyle(color: KartColors.muted),
              ),
              const SizedBox(height: 4),
              Text(
                'Order total: ${order.formattedTotal}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (next != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _advancingOrderId != null ? null : () => _advance(order),
                    child: _advancingOrderId == order.id
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                              semanticsLabel: 'Advancing order status',
                            ),
                          )
                        : Text('Mark $next'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String status) => Semantics(
    label: 'Order status: ${_label(status)}',
    child: Chip(
      label: Text(_label(status)),
      backgroundColor: const Color(0xFFE8F3EF),
      labelStyle: const TextStyle(
        color: Color(0xFF17634A),
        fontWeight: FontWeight.w700,
      ),
    ),
  );
  String _label(String status) => status[0].toUpperCase() + status.substring(1);
}
