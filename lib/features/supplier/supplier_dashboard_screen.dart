import '../../core/orders/order_progress.dart';
import 'supplier_order_actions.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/auth/clerk_context.dart';
import '../../core/orders/campus_order.dart';
import '../auth/sign_in_screen.dart';
import 'data/supplier_workspace_repository.dart';
import 'domain/supplier_workflow.dart';
import 'supplier_order_details_screen.dart';
import 'supplier_product_list_screen.dart';
import 'supplier_profile_screen.dart';

class SupplierDashboardScreen extends StatefulWidget {
  const SupplierDashboardScreen({
    super.key,
    this.repository,
    this.sessionToken,
  });

  final SupplierWorkspaceRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<SupplierDashboardScreen> createState() =>
      _SupplierDashboardScreenState();
}

class _SupplierDashboardScreenState extends State<SupplierDashboardScreen>
    with OrderUpdates<SupplierDashboardScreen> {
  late final SupplierWorkspaceRepository _repository;
  bool _fetching = false;
  List<CampusOrder> _orders = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    watchOrders(() => _loadOrders(silent: true));
    _repository = widget.repository ?? SupplierWorkspaceRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrders());
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = clerkAuthOrNull(context);
    if (auth == null) {
      throw StateError('Clerk authentication is unavailable in this preview.');
    }
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _loadOrders({bool silent = false}) async {
    if (!mounted || _fetching || _advancingOrderId != null) return;
    if (silent && (_loading || _error != null)) return;
    _fetching = true;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final orders = await _repository.assignedOrders(await _token());
      if (!mounted || (silent && _advancingOrderId != null)) return;
      if (silent) announceChanges(_orders, orders);
      setState(() {
        _orders = orders;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (silent && error is! CampusApiException) return;
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is CampusApiException
            ? switch (error.statusCode) {
                401 =>
                  'Your session has expired. Sign in again to view assigned orders.',
                403 =>
                  'Supplier access is unavailable. Contact the CampusKart administrator.',
                _ =>
                  'Assigned orders are temporarily unavailable. Retry when the service is ready.',
              }
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart supplier orders failed: $error');
    } finally {
      _fetching = false;
    }
  }

  String? _advancingOrderId;

  Future<void> _advance(CampusOrder order, {bool reject = false}) async {
    if (nextSupplierOrderStatus(order.status) == null ||
        _advancingOrderId != null) {
      return;
    }
    setState(() => _advancingOrderId = order.id);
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
    } catch (error) {
      debugPrint('CampusKart supplier status update failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to confirm the status update. Reconnect and refresh assigned orders before trying again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _advancingOrderId = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      automaticallyImplyLeading: false,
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
          tooltip: 'Refresh assigned orders',
          onPressed: _loading || _advancingOrderId != null ? null : _loadOrders,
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
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading assigned orders',
              ),
            )
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(hasScrollBody: false, child: _buildError()),
              ],
            )
          : _orders.isEmpty
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(
                          Icons.inbox_rounded,
                          size: 64,
                          color: KartColors.muted,
                          semanticLabel: 'No assigned orders',
                        ),
                        SizedBox(height: 16),
                        Text('No assigned orders yet.'),
                      ],
                    ),
                  ),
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
                  : 'Assigned orders unavailable',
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
                  : _loadOrders,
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

  Widget _orderCard(CampusOrder order) {
    final next = nextSupplierOrderStatus(order.status);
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                  _statusChip(order.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Pickup: ${order.pickupLocation} • ${order.pickupSchedule}',
                style: const TextStyle(color: KartColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                'Total: ${order.formattedTotal}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              for (final part in order.portions) ...[
                Text(part.items),
                if (part.reason != null) Text(part.reason!),
              ],
              if (order.status == 'placed')
                TextButton(
                  onPressed: _advancingOrderId == null
                      ? () => _advance(order, reject: true)
                      : null,
                  child: const Text('Reject order'),
                ),
              if (next != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: FilledButton(
                    onPressed: _advancingOrderId != null
                        ? null
                        : () => _advance(order),
                    child: _advancingOrderId == order.id
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                              semanticsLabel: 'Advancing order status',
                            ),
                          )
                        : Text(
                            supplierAction(next, next),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusChip(String status) => Semantics(
    label: 'Order status: ${_label(status)}',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF17634A).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        _label(status),
        style: const TextStyle(
          color: Color(0xFF17634A),
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    ),
  );
  String _label(String status) => status[0].toUpperCase() + status.substring(1);
}
