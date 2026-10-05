import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/domain/campus_order_status_event.dart';
import '../../core/orders/campus_order.dart';
import 'data/admin_order_repository.dart';
import 'domain/admin_order_workflow.dart';

class AdminOrderManagementScreen extends StatefulWidget {
  const AdminOrderManagementScreen({super.key});

  @override
  State<AdminOrderManagementScreen> createState() =>
      _AdminOrderManagementScreenState();
}

class _AdminOrderManagementScreenState
    extends State<AdminOrderManagementScreen> {
  final AdminOrderRepository _repository = AdminOrderRepository();
  final TextEditingController _supplierController = TextEditingController();
  List<CampusOrder> _orders = const [];
  String _status = 'all';
  bool _exceptionsOnly = false;
  DateTime? _from;
  DateTime? _to;
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _supplierController.dispose();
    super.dispose();
  }

  Future<String> _token() async =>
      (await ClerkAuth.of(context, listen: false).sessionToken()).jwt;

  String _dateValue(DateTime? value) {
    if (value == null) return '';
    return '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await _repository.list(
        await _token(),
        status: _status == 'all' ? null : _status,
        supplierId: _supplierController.text.trim(),
        from: _dateValue(_from),
        to: _dateValue(_to),
        issue: _exceptionsOnly ? 'cancelled' : null,
      );
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load order management data.';
      });
      debugPrint('CampusKart admin order management failed: $error');
    }
  }

  Future<void> _selectDate(bool isFrom) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _from : _to) ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (selected != null && mounted) {
      setState(() {
        if (isFrom) {
          _from = selected;
        } else {
          _to = selected;
        }
      });
      _load();
    }
  }

  Future<void> _advance(CampusOrder order) async {
    final next = nextAdminOrderStatus(order.status);
    if (next == null) return;
    final reason = TextEditingController();
    final confirmed = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Move ${order.orderReference} to ${_label(next)}?'),
        content: TextField(
          controller: reason,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Override reason',
            helperText: 'Required and recorded in order history.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = reason.text.trim();
              if (value.length < 3) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Enter a reason of at least 3 characters.'),
                  ),
                );
                return;
              }
              Navigator.pop(context, value);
            },
            child: Text('Move to ${_label(next)}'),
          ),
        ],
      ),
    );
    reason.dispose();
    if (confirmed == null || !mounted) return;

    setState(() => _busyId = order.id);
    try {
      final updated = await _repository.advance(
        await _token(),
        order,
        reason: confirmed,
      );
      if (!mounted) return;
      setState(() {
        _busyId = null;
        if (_status != 'all' && _status != updated.status) {
          _orders = _orders.where((item) => item.id != updated.id).toList();
        } else {
          _orders = [
            for (final item in _orders) item.id == updated.id ? updated : item,
          ];
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order moved to ${_label(next)}.')),
      );
    } on CampusApiException catch (error) {
      if (!mounted) return;
      setState(() => _busyId = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _history(CampusOrder order) async {
    try {
      final events = await _repository.history(await _token(), order.id);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        builder: (context) => SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                '${order.orderReference} history',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (events.isEmpty)
                const Text('No status events found.')
              else
                ...events.map(_historyItem),
            ],
          ),
        ),
      );
    } on CampusApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Widget _historyItem(CampusOrderStatusEvent event) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.history_rounded),
    title: Text(
      '${event.fromStatus == null ? 'Created' : _label(event.fromStatus!)} → ${_label(event.toStatus)}',
    ),
    subtitle: event.reason == null || event.reason!.isEmpty
        ? null
        : Text(event.reason!),
    trailing: Text(
      '${event.createdAt.day}/${event.createdAt.month}/${event.createdAt.year}',
    ),
  );

  void _clearFilters() {
    setState(() {
      _status = 'all';
      _exceptionsOnly = false;
      _from = null;
      _to = null;
      _supplierController.clear();
    });
    _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Order management'),
      backgroundColor: KartColors.surface,
      actions: [
        IconButton(
          tooltip: 'Clear filters',
          onPressed: _loading ? null : _clearFilters,
          icon: const Icon(Icons.filter_alt_off_outlined),
        ),
        IconButton(
          tooltip: 'Refresh orders',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading order management data'))
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: FilledButton.tonalIcon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(_error!),
                    ),
                  ),
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                _intro(),
                const SizedBox(height: 14),
                TextField(
                  controller: _supplierController,
                  onSubmitted: (_) => _load(),
                  decoration: InputDecoration(
                    labelText: 'Supplier ID',
                    hintText: 'Filter assigned supplier',
                    prefixIcon: const Icon(
                      Icons.storefront_outlined,
                      color: KartColors.muted,
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Apply supplier filter',
                      onPressed: _load,
                      icon: const Icon(Icons.arrow_forward_rounded),
                    ),
                    fillColor: KartColors.canvas,
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: KartColors.primary,
                        width: 1.2,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _statusFilters(),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Cancellation exceptions'),
                  subtitle: const Text(
                    'Show orders cancelled and needing follow-up.',
                  ),
                  value: _exceptionsOnly,
                  onChanged: (value) {
                    setState(() => _exceptionsOnly = value);
                    _load();
                  },
                ),
                Row(
                  children: [
                    Expanded(
                      child: _dateButton(
                        'From',
                        _from,
                        () => _selectDate(true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _dateButton('To', _to, () => _selectDate(false)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '${_orders.length} order${_orders.length == 1 ? '' : 's'}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                if (_orders.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text('No orders match these filters.'),
                    ),
                  )
                else
                  ..._orders.map(_orderCard),
              ],
            ),
          ),
  );

  Widget _intro() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KartColors.ink,
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Order control desk',
          style: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Filter fulfillment work, inspect recorded transitions, and document every administrator override.',
          style: TextStyle(color: Colors.white70, height: 1.35),
        ),
      ],
    ),
  );

  Widget _statusFilters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children:
          [
                'all',
                'placed',
                'accepted',
                'preparing',
                'ready',
                'completed',
                'cancelled',
              ]
              .map(
                (status) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(_label(status)),
                    selected: _status == status,
                    showCheckmark: false,
                    onSelected: (_) {
                      setState(() => _status = status);
                      _load();
                    },
                    selectedColor: KartColors.ink,
                    backgroundColor: KartColors.canvas,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    labelStyle: TextStyle(
                      color: _status == status ? Colors.white : KartColors.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              )
              .toList(growable: false),
    ),
  );

  Widget _dateButton(String label, DateTime? date, VoidCallback onPressed) =>
      OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.calendar_today_outlined, size: 18),
        label: Text(
          date == null ? label : '${date.day}/${date.month}/${date.year}',
        ),
      );

  Widget _orderCard(CampusOrder order) {
    final busy = _busyId == order.id;
    final canAdvance = const [
      'placed',
      'accepted',
      'preparing',
      'ready',
    ].contains(order.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KartColors.canvas,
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
            '${order.pickupLocation} • ${order.pickupWindow}',
            style: const TextStyle(color: KartColors.muted),
          ),
          const SizedBox(height: 4),
          Text(
            order.formattedTotal,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: busy ? null : () => _history(order),
                icon: const Icon(Icons.history_rounded),
                label: const Text('History'),
              ),
              const SizedBox(width: 10),
              if (canAdvance)
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: busy ? null : () => _advance(order),
                    child: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Updating order status',
                            ),
                          )
                        : Text('Move to ${_nextLabel(order.status)}'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String status) => Semantics(
    label: 'Order status: ${_label(status)}',
    child: Chip(
      label: Text(_label(status)),
      backgroundColor: _statusColor(status).withValues(alpha: 0.12),
      labelStyle: TextStyle(
        color: _statusColor(status),
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Color _statusColor(String status) => switch (status) {
    'completed' => const Color(0xFF17634A),
    'cancelled' => KartColors.primary,
    'ready' => const Color(0xFF17634A),
    'placed' => const Color(0xFF9A6500),
    _ => KartColors.muted,
  };

  String _nextLabel(String status) => switch (status) {
    'placed' => 'Accepted',
    'accepted' => 'Preparing',
    'preparing' => 'Ready',
    'ready' => 'Completed',
    _ => status,
  };

  String _label(String value) => value
      .split('_')
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}
