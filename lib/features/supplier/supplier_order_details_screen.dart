import 'supplier_order_actions.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import '../auth/sign_in_screen.dart';
import 'data/supplier_workspace_repository.dart';
import 'domain/supplier_workflow.dart';

class SupplierOrderDetailsScreen extends StatefulWidget {
  const SupplierOrderDetailsScreen({
    super.key,
    required this.orderId,
    this.repository,
    this.sessionToken,
  });

  final String orderId;
  final SupplierWorkspaceRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<SupplierOrderDetailsScreen> createState() =>
      _SupplierOrderDetailsScreenState();
}

class _SupplierOrderDetailsScreenState
    extends State<SupplierOrderDetailsScreen> {
  late final SupplierWorkspaceRepository _repository;
  bool _fetching = false;
  CampusOrder? _order;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? SupplierWorkspaceRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrder());
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _loadOrder() async {
    if (!mounted || _fetching || _saving) return;
    _fetching = true;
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
        _error = error is CampusApiException
            ? switch (error.statusCode) {
                401 =>
                  'Your session has expired. Sign in again to view this assigned order.',
                403 =>
                  'You no longer have access to this assigned order. Contact the CampusKart administrator.',
                _ =>
                  'Assigned order details are temporarily unavailable. Retry when the service is ready.',
              }
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart supplier order detail failed: $error');
    } finally {
      _fetching = false;
    }
  }

  Future<void> _advanceOrder({bool reject = false}) async {
    final order = _order;
    if (order == null || _saving || _loading || _error != null) return;
    final next = reject ? 'rejected' : nextSupplierOrderStatus(order.status);
    if (next == null) return;

    setState(() => _saving = true);
    try {
      if (order.status == 'ready' && !await confirmPickup(context, order)) {
        return;
      }
      if (!mounted) return;
      final reason = reject ? await rejectionReason(context) : null;
      if (!mounted || (reject && reason == null)) return;
      final updated = reject
          ? await _repository.reject(await _token(), order, reason!)
          : await _repository.advanceOrder(await _token(), order);
      if (!mounted) return;
      setState(() {
        _order = updated;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order marked ${_label(next).toLowerCase()}.')),
      );
    } on CampusApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      debugPrint('CampusKart supplier order update failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to confirm the status update. Reconnect and refresh this order before trying again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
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
            onPressed: _loading || _saving ? null : _loadOrder,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadOrder,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading order details',
                ),
              )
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
                  for (final part in order.portions)
                    if (part.reason != null) Text(part.reason!),
                  if (order.status == 'placed')
                    OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => _advanceOrder(reject: true),
                      child: const Text('Reject order'),
                    ),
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
                        _saving
                            ? 'Updating order...'
                            : supplierAction(next, _label(next)),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _errorState() {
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
                  : 'Assigned order details unavailable',
            ),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: KartColors.muted, height: 1.45),
            ),
            const SizedBox(height: 16),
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
                  : _loadOrder,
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

  Widget _summaryCard(CampusOrder order) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KartColors.ink,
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
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            _statusChip(order.status),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Placed ${_formatDate(order.createdAt)}',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        const SizedBox(height: 4),
        Text(
          order.formattedTotal,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  Widget _itemCard(CampusOrderItem item) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: KartColors.canvas,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: KartColors.surface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Icons.inventory_2_outlined,
            size: 20,
            color: KartColors.primary,
            semanticLabel: 'Product item: ${item.productName}',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.productName,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${item.quantity} ${item.unit}',
                style: const TextStyle(color: KartColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        Text(
          item.formattedLineTotal,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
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
                order.pickupSchedule,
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
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        _label(status),
        style: const TextStyle(
          color: KartColors.ink,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );

  String _label(String status) => status.isEmpty
      ? status
      : '${status[0].toUpperCase()}${status.substring(1)}';

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}
