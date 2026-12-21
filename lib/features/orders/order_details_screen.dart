import '../../core/orders/order_progress.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import '../auth/sign_in_screen.dart';
import '../cart/shopping_cart_screen.dart';
import 'data/staff_order_repository.dart';
import 'help_support_screen.dart';
import 'order_tracking_screen.dart';
import '../payments/order_payment_screen.dart';

class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({
    super.key,
    required this.order,
    this.repository,
    this.sessionToken,
  });

  final CampusOrder order;
  final StaffOrderRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  late final StaffOrderRepository _repository;
  late CampusOrder _order = widget.order;
  bool _loading = true;
  bool _reordering = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? StaffOrderRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrder());
  }

  Future<void> _loadOrder() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tokenProvider = widget.sessionToken;
      final auth = tokenProvider == null
          ? ClerkAuth.of(context, listen: false)
          : null;
      final token = tokenProvider != null
          ? await tokenProvider()
          : (await auth!.sessionToken()).jwt;
      final order = await _repository.get(token, _order.id);
      if (!mounted) return;
      setState(() => _order = order);
    } on CampusApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.statusCode == 401
            ? 'Your session has expired. Sign in again to view this order.'
            : 'Order details are temporarily unavailable. Retry when the service is ready.';
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error =
              'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
        });
      }
      debugPrint('CampusKart order details failed: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.canvas,
    appBar: AppBar(
      title: const Text('Order details'),
      actions: [
        TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => HelpSupportScreen(initialOrder: _order),
            ),
          ),
          child: const Text('Help'),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _loadOrder,
      child: _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(hasScrollBody: false, child: _buildError()),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                _buildHeader(),
                const SizedBox(height: 12),
                _buildStatusCard(),
                OrderProgress(_order),
                const SizedBox(height: 12),
                if (_order.portions.isEmpty)
                  _buildItemsCard()
                else
                  _section(
                    title: 'Order total',
                    child: _line('Total', _order.formattedTotal, bold: true),
                  ),
                const SizedBox(height: 12),
                _buildPickupCard(),
                OutlinedButton.icon(
                  onPressed: _loading
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OrderPaymentScreen(order: _order),
                          ),
                        ),
                  icon: const Icon(Icons.payments_outlined, size: 20),
                  label: const Text('Payment status and options'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _loading || _reordering || _order.items.isEmpty
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OrderTrackingScreen(order: _order),
                          ),
                        ),
                  icon: const Icon(Icons.timeline_rounded, size: 20),
                  label: const Text('Track order'),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _loading || _reordering || _order.items.isEmpty
                      ? null
                      : _reorder,
                  icon: _reordering
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Adding to basket',
                          ),
                        )
                      : const Icon(Icons.replay_rounded, size: 20),
                  label: Text(_reordering ? 'Adding to basket…' : 'Reorder'),
                ),
              ],
            ),
    ),
    bottomNavigationBar: _loading
        ? Semantics(
            label: 'Refreshing order details',
            child: LinearProgressIndicator(minHeight: 2),
          )
        : null,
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
              size: 56,
              color: KartColors.muted,
              semanticLabel: isExpired
                  ? 'Session expired'
                  : 'Order details unavailable',
            ),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: KartColors.muted, height: 1.45),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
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

  Widget _buildHeader() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KartColors.surface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Order #${_order.orderReference}',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          _formatDate(_order.createdAt),
          style: const TextStyle(color: KartColors.muted, fontSize: 13),
        ),
      ],
    ),
  );

  Widget _buildStatusCard() => _section(
    title: 'Status',
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          _statusLabel(_order.status),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        _statusChip(_order.status),
      ],
    ),
  );

  Widget _buildItemsCard() => _section(
    title: 'Items',
    child: _order.items.isEmpty
        ? const Text('No item details were returned for this order.')
        : Column(
            children: [
              for (var index = 0; index < _order.items.length; index++) ...[
                if (index > 0) const Divider(height: 24),
                _buildItem(_order.items[index]),
              ],
              const Divider(height: 28),
              _line('Total', _order.formattedTotal, bold: true),
            ],
          ),
  );

  Widget _buildPickupCard() => _section(
    title: 'Pickup details',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _line('Collection point', _order.pickupLocation),
        const SizedBox(height: 10),
        _line('Pickup window', _order.pickupSchedule),
      ],
    ),
  );

  Future<void> _reorder() async {
    setState(() => _reordering = true);
    try {
      final token = (await ClerkAuth.of(
        context,
        listen: false,
      ).sessionToken()).jwt;
      final result = await _repository.addPreviousItemsToCart(token, _order);
      if (!mounted) return;
      if (result.addedCount > 0) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ShoppingCartScreen()),
        );
      }
      if (!mounted) return;
      final message = result.unavailableNames.isEmpty
          ? 'Previous items were added to your basket.'
          : '${result.addedCount} item(s) added. Unavailable: ${result.unavailableNames.join(', ')}.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } on CampusApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _reordering = false);
    }
  }

  Widget _buildItem(CampusOrderItem item) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: KartColors.canvas,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text('${item.quantity}×'),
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
              'Per ${item.unit}',
              style: const TextStyle(color: KartColors.muted),
            ),
          ],
        ),
      ),
      Text(
        item.formattedLineTotal,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ],
  );

  Widget _section({required String title, required Widget child}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KartColors.surface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );

  Widget _line(String label, String value, {bool bold = false}) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: const TextStyle(color: KartColors.muted)),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ),
    ],
  );

  Widget _statusChip(String status) => Semantics(
    label: 'Order status: ${_statusLabel(status)}',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F3EF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        _statusLabel(status),
        style: const TextStyle(
          color: Color(0xFF17634A),
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );

  String _statusLabel(String status) => switch (status) {
    'placed' => 'Placed',
    'accepted' => 'Accepted',
    'preparing' => 'Preparing',
    'ready' => 'Ready for pickup',
    'completed' => 'Completed',
    'cancelled' => 'Cancelled',
    'rejected' => 'Rejected',
    _ => status,
  };

  String _formatDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year} • ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}
