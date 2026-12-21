import '../../core/orders/order_progress.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import '../auth/sign_in_screen.dart';
import 'data/staff_order_repository.dart';
import 'help_support_screen.dart';

class OrderTrackingScreen extends StatefulWidget {
  const OrderTrackingScreen({
    super.key,
    required this.order,
    this.repository,
    this.sessionToken,
  });

  final CampusOrder order;
  final StaffOrderRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen>
    with OrderUpdates<OrderTrackingScreen> {
  late final StaffOrderRepository _repository;
  late CampusOrder _order = widget.order;
  bool _refreshing = false;
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    watchOrders(() => _refresh(silent: true));
    _repository = widget.repository ?? StaffOrderRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<String> _token() async {
    final tokenProvider = widget.sessionToken;
    if (tokenProvider != null) return tokenProvider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!mounted || _refreshing || (silent && (!_loaded || _error != null))) {
      return;
    }
    setState(() {
      _refreshing = true;
      _error = null;
    });
    try {
      final order = await _repository.get(await _token(), _order.id);
      if (mounted) {
        setState(() {
          _order = order;
          _loaded = true;
        });
      }
    } on CampusApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.statusCode == 401
              ? 'Your session has expired. Sign in again to track this order.'
              : 'Order tracking is temporarily unavailable. Retry when the service is ready.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error =
              'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
        });
      }
      debugPrint('CampusKart order tracking failed: $error');
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Track order'),
      actions: [
        IconButton(
          onPressed: !_loaded || _refreshing ? null : _refresh,
          tooltip: 'Refresh tracking status',
          icon: _refreshing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Refreshing tracking status',
                  ),
                )
              : const Icon(Icons.refresh_rounded),
        ),
        IconButton(
          tooltip: 'Help with this order',
          onPressed: !_loaded || _error != null
              ? null
              : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HelpSupportScreen(initialOrder: _order),
                  ),
                ),
          icon: const Icon(Icons.help_outline_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _refresh,
      child: !_loaded && _error == null
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading order tracking',
              ),
            )
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(hasScrollBody: false, child: _buildError()),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Order #${_order.orderReference}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: KartColors.muted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _statusTitle(_order.status),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 24),
                OrderProgress(_order),
                if (_order.status == 'cancelled' || _order.status == 'rejected')
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFDECEB),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.cancel_rounded,
                          color: Color(0xFFC0392B),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _order.status == 'rejected'
                                ? 'All suppliers declined this order.'
                                : 'This order has been cancelled.',
                            style: TextStyle(
                              color: Color(0xFFC0392B),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  _buildTimeline(),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: KartColors.canvas,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Pickup details',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _order.pickupLocation,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pickup window: ${_order.pickupSchedule}',
                        style: const TextStyle(color: KartColors.muted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Order total: ${_order.formattedTotal}',
                        style: const TextStyle(color: KartColors.muted),
                      ),
                    ],
                  ),
                ),
                if (_order.canCancel) ...[
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: _refreshing ? null : _cancelOrder,
                    icon: const Icon(Icons.close_rounded),
                    label: const Text('Cancel order'),
                  ),
                ],
              ],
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
                  : 'Order tracking unavailable',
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
                  : _refresh,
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

  Future<void> _cancelOrder() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: const Text(
          'Cancellation is available only before the order is accepted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _refreshing = true);
    try {
      final order = await _repository.cancel(await _token(), _order.id);
      if (mounted) setState(() => _order = order);
    } on CampusApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (error) {
      debugPrint('CampusKart order cancellation failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to confirm cancellation. Reconnect and refresh the order status before trying again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Widget _buildTimeline() {
    const states = ['placed', 'accepted', 'preparing', 'ready', 'completed'];
    final current = states.indexOf(_order.status);
    final active = current < 0 ? 0 : current;
    return Column(
      children: [
        for (var index = 0; index < states.length; index++)
          _timelineStep(
            states[index],
            index,
            active,
            index == states.length - 1,
          ),
      ],
    );
  }

  Widget _timelineStep(String status, int index, int active, bool last) {
    final completed = index <= active;
    final current = index == active;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: current
                    ? KartColors.primary.withValues(alpha: 0.2)
                    : completed
                    ? KartColors.primary
                    : KartColors.line,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: current
                        ? KartColors.primary
                        : completed
                        ? Colors.white
                        : KartColors.canvas,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            if (!last)
              Container(
                width: 2,
                height: 42,
                color: index < active ? KartColors.primary : KartColors.line,
              ),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Text(
              _statusTitle(status),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: completed ? KartColors.ink : KartColors.muted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _statusTitle(String status) => switch (status) {
    'placed' => 'Order placed',
    'accepted' => 'Order accepted',
    'preparing' => 'Preparing your order',
    'ready' => 'Ready for pickup',
    'completed' => 'Completed',
    'cancelled' => 'Cancelled',
    'rejected' => 'Rejected',
    _ => status,
  };
}
