import '../../core/orders/order_progress.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import '../../core/widgets/kart_ui.dart';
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
    backgroundColor: KartColors.canvas,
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
              padding: const EdgeInsets.all(16),
              children: [
                KartCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.receipt_long_outlined,
                            size: 19,
                            color: KartColors.primaryDark,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Order #${_order.orderReference}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: KartColors.inkSoft,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _statusTitle(_order.status),
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OrderProgress(_order),
                      const SizedBox(height: 8),
                      if (_order.status == 'cancelled' ||
                          _order.status == 'rejected')
                        KartBanner(
                          tone: KartTone.danger,
                          icon: Icons.cancel_outlined,
                          message: _order.status == 'rejected'
                              ? 'All suppliers declined this order.'
                              : 'This order has been cancelled.',
                        )
                      else
                        _buildTimeline(),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                KartCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Pickup details',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      KartInfoRow(
                        label: 'Location',
                        value: _order.pickupLocation,
                      ),
                      const SizedBox(height: 8),
                      KartInfoRow(
                        label: 'Pickup window',
                        value: _order.pickupSchedule,
                      ),
                      const SizedBox(height: 8),
                      KartInfoRow(
                        label: 'Order total',
                        value: _order.formattedTotal,
                        bold: true,
                      ),
                    ],
                  ),
                ),
                if (_order.canCancel) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _refreshing ? null : _cancelOrder,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: KartColors.danger,
                        side: BorderSide(
                          color: KartColors.danger.withValues(alpha: 0.35),
                        ),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Cancel order'),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                KartCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => HelpSupportScreen(initialOrder: _order),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: KartColors.subtle,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.support_agent_rounded,
                          size: 20,
                          color: KartColors.ink,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Need help with this order?',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: KartColors.ink,
                              ),
                            ),
                            SizedBox(height: 1),
                            Text(
                              'Report a missing or wrong item',
                              style: TextStyle(
                                fontSize: 12,
                                color: KartColors.muted,
                              ),
                            ),
                          ],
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
              ],
            ),
    ),
  );

  Widget _buildError() {
    final isExpired = _error!.contains('session has expired');
    return KartStateView(
      icon: isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
      tone: isExpired ? KartTone.warning : KartTone.neutral,
      semanticLabel: isExpired
          ? 'Session expired'
          : 'Order tracking unavailable',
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
          : _refresh,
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
      if (mounted) KartToast.error(context, error.message);
    } catch (error) {
      debugPrint('CampusKart order cancellation failed: $error');
      if (mounted) {
        KartToast.error(
          context,
          'Unable to confirm cancellation. Reconnect and refresh the order status before trying again.',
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
