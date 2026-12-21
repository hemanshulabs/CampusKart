import '../../core/orders/order_progress.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import '../../core/widgets/kart_ui.dart';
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                _buildHeader(),
                if (_order.portions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  KartCard(
                    padding: const EdgeInsets.all(16),
                    child: OrderProgress(_order),
                  ),
                ],
                const SizedBox(height: 12),
                _buildPickupAndPaymentCard(),
                const SizedBox(height: 12),
                if (_order.portions.isEmpty) _buildItemsCard(),
              ],
            ),
    ),
    bottomNavigationBar: _error != null
        ? null
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_loading)
                Semantics(
                  label: 'Refreshing order details',
                  child: const LinearProgressIndicator(minHeight: 2),
                ),
              KartBottomDock(
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed:
                              _loading || _reordering || _order.items.isEmpty
                              ? null
                              : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        OrderTrackingScreen(order: _order),
                                  ),
                                ),
                          icon: const Icon(Icons.timeline_rounded, size: 18),
                          label: const Text('Track order'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed:
                              _loading || _reordering || _order.items.isEmpty
                              ? null
                              : _reorder,
                          icon: _reordering
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                    semanticsLabel: 'Adding to basket',
                                  ),
                                )
                              : const Icon(Icons.replay_rounded, size: 18),
                          label: Text(_reordering ? 'Adding…' : 'Reorder'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
  );

  Widget _buildError() {
    final isExpired = _error!.contains('session has expired');
    return KartStateView(
      icon: isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
      tone: isExpired ? KartTone.warning : KartTone.neutral,
      semanticLabel: isExpired
          ? 'Session expired'
          : 'Order details unavailable',
      message: _error!,
      actionLabel: isExpired ? 'Sign in' : 'Retry',
      actionIcon: isExpired ? Icons.login_rounded : Icons.refresh_rounded,
      onAction: isExpired
          ? () async {
              await ClerkAuth.of(context, listen: false).signOut();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const SignInScreen()),
                (route) => false,
              );
            }
          : _loadOrder,
    );
  }

  Widget _buildHeader() => KartCard(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KartOrderHeading(
          reference: 'Order #${_order.orderReference}',
          status: _statusChip(_order.status),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                _statusLabel(_order.status),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: KartColors.ink,
                ),
              ),
            ),
            Text(
              _order.formattedTotal,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.35,
                color: KartColors.ink,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          _formatDate(_order.createdAt),
          style: const TextStyle(color: KartColors.muted, fontSize: 12.5),
        ),
      ],
    ),
  );

  Widget _buildItemsCard() => _section(
    title: 'Items',
    child: _order.items.isEmpty
        ? const Text(
            'No item details were returned for this order.',
            style: TextStyle(color: KartColors.muted),
          )
        : Column(
            children: [
              for (var index = 0; index < _order.items.length; index++) ...[
                if (index > 0) const Divider(height: 22, thickness: 0.75),
                _buildItem(_order.items[index]),
              ],
              const Divider(height: 26, thickness: 0.75),
              _line('Total', _order.formattedTotal, bold: true),
            ],
          ),
  );

  Widget _buildPickupAndPaymentCard() => KartCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pickup details',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: KartColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              _line('Collection point', _order.pickupLocation),
              const SizedBox(height: 8),
              _line('Pickup window', _order.pickupSchedule),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 0.75),
        InkWell(
          onTap: _loading
              ? null
              : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrderPaymentScreen(order: _order),
                  ),
                ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: KartColors.subtle,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.payments_outlined,
                    size: 19,
                    color: KartColors.ink,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Payment status and options',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: KartColors.ink,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: KartColors.muted,
                ),
              ],
            ),
          ),
        ),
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
      if (result.unavailableNames.isEmpty) {
        KartToast.success(context, 'Previous items were added to your basket.');
      } else {
        KartToast.info(
          context,
          '${result.addedCount} item(s) added. Unavailable: ${result.unavailableNames.join(', ')}.',
        );
      }
    } on CampusApiException catch (error) {
      if (mounted) KartToast.error(context, error.message);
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

  Widget _section({required String title, required Widget child}) => KartCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: KartColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );

  Widget _line(String label, String value, {bool bold = false}) =>
      KartInfoRow(label: label, value: value, bold: bold);

  Widget _statusChip(String status) => KartStatusBadge(
    label: _statusLabel(status),
    semanticLabel: 'Order status: ${_statusLabel(status)}',
    tone: switch (status) {
      'completed' || 'ready' => KartTone.success,
      'cancelled' => KartTone.danger,
      'placed' => KartTone.warning,
      _ => KartTone.info,
    },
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
