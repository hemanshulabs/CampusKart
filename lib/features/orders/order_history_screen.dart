import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import '../../core/widgets/kart_ui.dart';
import '../auth/sign_in_screen.dart';
import 'data/staff_order_repository.dart';
import 'order_details_screen.dart';
import 'order_tracking_screen.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key, this.repository, this.sessionToken});

  final StaffOrderRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  late final StaffOrderRepository _repository;
  List<CampusOrder> _orders = const [];
  String _filter = 'All';
  bool _loading = true;
  String? _error;

  List<CampusOrder> get _visibleOrders => switch (_filter) {
    'Active' =>
      _orders
          .where(
            (o) => !{'completed', 'cancelled', 'rejected'}.contains(o.status),
          )
          .toList(growable: false),
    'Completed' =>
      _orders.where((o) => o.status == 'completed').toList(growable: false),
    'Cancelled' =>
      _orders
          .where((o) => {'cancelled', 'rejected'}.contains(o.status))
          .toList(growable: false),
    _ => _orders,
  };

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? StaffOrderRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrders());
  }

  Future<void> _loadOrders() async {
    try {
      final tokenProvider = widget.sessionToken;
      final auth = tokenProvider == null
          ? ClerkAuth.of(context, listen: false)
          : null;
      final token = tokenProvider != null
          ? await tokenProvider()
          : (await auth!.sessionToken()).jwt;
      final orders = await _repository.list(token);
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
        _error = error is CampusApiException && error.statusCode == 401
            ? 'Your session has expired. Sign in again to view your orders.'
            : error is CampusApiException
            ? 'Your orders are temporarily unavailable. Retry when the service is ready.'
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart order history failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.canvas,
    appBar: AppBar(title: const Text('Orders')),
    body: RefreshIndicator(
      onRefresh: _loadOrders,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading order history',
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
          ? const CustomScrollView(
              physics: AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: KartStateView(
                    icon: Icons.receipt_long_rounded,
                    semanticLabel: 'No orders yet',
                    title: 'No orders yet',
                    message: 'Your confirmed orders will appear here.',
                  ),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', 'Active', 'Completed', 'Cancelled']
                        .map(
                          (filter) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(filter),
                              selected: _filter == filter,
                              onSelected: (_) =>
                                  setState(() => _filter = filter),
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
                ),
                const SizedBox(height: 14),
                if (_visibleOrders.isEmpty)
                  KartStateView(
                    icon: Icons.filter_list_off_rounded,
                    title: 'No $_filter orders',
                    message: 'Try another filter to see your other orders.',
                  )
                else
                  for (final order in _visibleOrders) ...[
                    _buildOrderCard(order),
                    const SizedBox(height: 10),
                  ],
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
          : 'Order history unavailable',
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
          : () {
              setState(() {
                _loading = true;
                _error = null;
              });
              _loadOrders();
            },
    );
  }

  Widget _buildOrderCard(CampusOrder order) {
    final active = !{
      'completed',
      'cancelled',
      'rejected',
    }.contains(order.status);
    return KartCard(
      padding: const EdgeInsets.all(16),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => OrderDetailsScreen(order: order)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KartOrderHeading(
            reference: order.orderReference,
            status: KartStatusBadge(
              label: _label(order.status),
              semanticLabel: 'Order status: ${_label(order.status)}',
              tone: _tone(order.status),
            ),
          ),
          const SizedBox(height: 4),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.pickupLocation,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: KartColors.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(order.createdAt),
                      style: const TextStyle(
                        fontSize: 12,
                        color: KartColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                order.formattedTotal,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: KartColors.ink,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, thickness: 0.75),
          ),
          Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Text(
                      'View details',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: KartColors.inkSoft,
                      ),
                    ),
                    SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 17,
                      color: KartColors.muted,
                    ),
                  ],
                ),
              ),
              if (active)
                SizedBox(
                  height: 48,
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: KartColors.primarySoft,
                      foregroundColor: KartColors.primaryDark,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'CampusSans',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OrderTrackingScreen(order: order),
                      ),
                    ),
                    child: const Text('Track'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  KartTone _tone(String status) => switch (status) {
    'completed' || 'ready' => KartTone.success,
    'cancelled' => KartTone.danger,
    'placed' => KartTone.warning,
    _ => KartTone.info,
  };

  String _label(String status) =>
      status.isEmpty ? status : status[0].toUpperCase() + status.substring(1);

  String _formatDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year} • ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}
