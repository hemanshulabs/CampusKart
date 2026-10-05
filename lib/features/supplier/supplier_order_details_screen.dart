import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import 'data/supplier_workspace_repository.dart';
import 'domain/supplier_workflow.dart';

class SupplierOrderDetailsScreen extends StatefulWidget {
  const SupplierOrderDetailsScreen({super.key, required this.orderId});

  final String orderId;

  @override
  State<SupplierOrderDetailsScreen> createState() =>
      _SupplierOrderDetailsScreenState();
}

class _SupplierOrderDetailsScreenState
    extends State<SupplierOrderDetailsScreen> {
  final SupplierWorkspaceRepository _repository = SupplierWorkspaceRepository();
  CampusOrder? _order;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrder());
  }

  Future<String> _token() async =>
      (await ClerkAuth.of(context, listen: false).sessionToken()).jwt;

  Future<void> _loadOrder() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final order = await _repository.assignedOrder(
        await _token(),
        widget.orderId,
      );
      if (!mounted) return;
      setState(() {
        _order = order;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load this assigned order.';
      });
      debugPrint('CampusKart supplier order detail failed: $error');
    }
  }

  Future<void> _advanceOrder() async {
    final order = _order;
    if (order == null) return;
    final next = nextSupplierOrderStatus(order.status);
    if (next == null) return;

    setState(() => _saving = true);
    try {
      final updated = await _repository.advanceOrder(await _token(), order);
      if (!mounted) return;
      setState(() {
        _order = updated;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order marked ${_label(next).toLowerCase()}.')),
      );
    } on CampusApiException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(
        title: Text(order?.orderReference ?? 'Order details'),
        backgroundColor: KartColors.surface,
        actions: [
          IconButton(
            tooltip: 'Refresh order',
            onPressed: _loading ? null : _loadOrder,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadOrder,
        child: _loading
            ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading order details'))
            : _error != null
            ? CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _errorState(),
                  ),
                ],
              )
            : order == null
            ? CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: const SizedBox.shrink(),
                  ),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  _summaryCard(order),
                  const SizedBox(height: 16),
                  _sectionTitle('Items to prepare'),
                  const SizedBox(height: 8),
                  ...order.items.map(_itemCard),
                  const SizedBox(height: 16),
                  _pickupCard(order),
                  if (nextSupplierOrderStatus(order.status)
                      case final next?) ...[
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: _saving ? null : _advanceOrder,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Updating order status',
                              ),
                            )
                          : const Icon(Icons.arrow_forward_rounded),
                      label: Text(
                        _saving ? 'Updating order...' : 'Mark ${_label(next)}',
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _errorState() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 42,
            color: KartColors.muted,
          ),
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: _loadOrder,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );

  Widget _summaryCard(CampusOrder order) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: KartColors.ink,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                order.orderReference,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            _statusChip(order.status),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Placed ${_formatDate(order.createdAt)}',
          style: const TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 4),
        Text(
          order.formattedTotal,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  Widget _itemCard(CampusOrderItem item) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: KartColors.canvas,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: KartColors.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.inventory_2_outlined,
            color: KartColors.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.productName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                '${item.quantity} ${item.unit}',
                style: const TextStyle(color: KartColors.muted),
              ),
            ],
          ),
        ),
        Text(
          item.formattedLineTotal,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );

  Widget _pickupCard(CampusOrder order) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3E9),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.schedule_rounded, color: KartColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pickup handoff',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(order.pickupLocation),
              Text(
                order.pickupWindow,
                style: const TextStyle(color: KartColors.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _sectionTitle(String title) => Text(
    title,
    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
  );

  Widget _statusChip(String status) => Semantics(
    label: 'Order status: ${_label(status)}',
    child: Chip(
      label: Text(_label(status)),
      backgroundColor: Colors.white,
      labelStyle: const TextStyle(
        color: KartColors.ink,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  String _label(String status) => status.isEmpty
      ? status
      : '${status[0].toUpperCase()}${status.substring(1)}';

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}
