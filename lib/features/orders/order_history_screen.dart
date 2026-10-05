import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import 'order_tracking_screen.dart';
import 'order_details_screen.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  final CampusApiClient _apiClient = CampusApiClient();
  List<CampusOrder> _orders = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrders());
  }

  Future<void> _loadOrders() async {
    try {
      final token = (await ClerkAuth.of(
        context,
        listen: false,
      ).sessionToken()).jwt;
      final orders = await _apiClient.getOrders(token);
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
        _error = 'Unable to load your orders. Retry when connected.';
      });
      debugPrint('CampusKart order history failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.canvas,
    appBar: AppBar(title: const Text('Orders')),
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
        ? _buildEmpty()
        : RefreshIndicator(
            onRefresh: _loadOrders,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _orders.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (_, index) => _buildOrderCard(_orders[index]),
            ),
          ),
  );

  Widget _buildEmpty() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: const [
        Icon(Icons.receipt_long_rounded, size: 72, color: KartColors.muted),
        SizedBox(height: 16),
        Text(
          'No orders yet',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        SizedBox(height: 8),
        Text(
          'Your confirmed orders will appear here.',
          style: TextStyle(color: KartColors.muted),
        ),
      ],
    ),
  );

  Widget _buildOrderCard(CampusOrder order) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KartColors.surface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                order.orderReference,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            _statusChip(order.status),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${order.pickupLocation} • ${order.formattedTotal}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          _formatDate(order.createdAt),
          style: const TextStyle(fontSize: 12, color: KartColors.muted),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrderDetailsScreen(order: order),
                  ),
                ),
                child: const Text('View details'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonal(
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

  Widget _statusChip(String status) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFE8F3EF),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      _label(status),
      style: const TextStyle(
        color: Color(0xFF17634A),
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  String _label(String status) => status[0].toUpperCase() + status.substring(1);
  String _formatDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year} • ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}
