import '../../core/orders/order_progress.dart';
import '../../core/auth/campus_api_client.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../../core/domain/campus_order_status_event.dart';
import '../../core/orders/campus_order.dart';
import 'data/admin_order_repository.dart';
import 'domain/admin_order_workflow.dart';
import '../auth/sign_in_screen.dart';
import 'widgets/admin_audited_action_dialog.dart';

class AdminOrderManagementScreen extends StatefulWidget {
  const AdminOrderManagementScreen({
    super.key,
    this.repository,
    this.sessionToken,
  });
  final AdminOrderRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<AdminOrderManagementScreen> createState() =>
      _AdminOrderManagementScreenState();
}

class _AdminOrderManagementScreenState extends State<AdminOrderManagementScreen>
    with OrderUpdates<AdminOrderManagementScreen> {
  late final AdminOrderRepository _repository;
  bool _fetching = false;
  bool _working = false;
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
    watchOrders(() => _load(silent: true));
    _repository = widget.repository ?? AdminOrderRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _supplierController.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    if (widget.sessionToken != null) return widget.sessionToken!();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  String _dateValue(DateTime? value) {
    if (value == null) return '';
    return '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted || _fetching || _working) return;
    if (silent && (_loading || _error != null)) return;
    _fetching = true;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final orders = await _repository.list(
        await _token(),
        status: _status == 'all' ? null : _status,
        supplierId: _supplierController.text.trim(),
        from: _dateValue(_from),
        to: _dateValue(_to),
        issue: _exceptionsOnly ? 'cancelled' : null,
      );
      if (!mounted || (silent && _working)) return;
      if (silent) announceChanges(_orders, orders);
      setState(() {
        _orders = orders;
        _loading = false;
      });
    } catch (error) {
      if (silent && error is! CampusApiException) return;
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = adminLoadFailureMessage(error, 'Order management');
      });
      debugPrint('CampusKart admin order management failed: $error');
    } finally {
      _fetching = false;
    }
  }

  Future<void> _selectDate(bool isFrom) async {
    if (_working || _loading) return;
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

  Widget _overrideButton(CampusOrder order, OrderPortion part) {
    final next = nextAdminOrderStatus(part.status);
    if (next == null) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      enabled: !_working,
      tooltip: 'Override supplier status',
      itemBuilder: (_) => [
        PopupMenuItem(value: next, child: Text('Move to ${_label(next)}')),
        const PopupMenuItem(
          value: 'cancelled',
          child: Text('Cancel these items'),
        ),
      ],
      onSelected: (status) async {
        if (_working) return;
        setState(() => _working = true);
        CampusOrder? updated;
        try {
          updated = await showDialog<CampusOrder>(
            context: context,
            barrierDismissible: false,
            builder: (_) => AdminAuditedActionDialog<CampusOrder>(
              title: status == 'completed' && order.needsCash
                  ? 'Confirm ${part.amount} received and items collected from ${part.name}?'
                  : 'Override ${part.name} to ${_label(status)}?',
              actionLabel: 'Confirm override',
              submit: (_, reason) async => _repository.overridePortion(
                await _token(),
                order,
                part,
                status,
                reason,
              ),
            ),
          );
        } finally {
          if (mounted) setState(() => _working = false);
        }
        if (mounted && updated != null) await _load();
      },
      child: const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Text(
          'Admin override',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Future<void> _advance(CampusOrder order) async {
    if (_working || _loading || _error != null) return;
    final next = nextAdminOrderStatus(order.status);
    if (next == null) return;
    setState(() => _working = true);
    try {
      final updated = await showDialog<CampusOrder>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AdminAuditedActionDialog<CampusOrder>(
          title: 'Move ${order.orderReference} to ${_label(next)}?',
          actionLabel: 'Move to ${_label(next)}',
          submit: (_, reason) async =>
              _repository.advance(await _token(), order, reason: reason),
        ),
      );
      if (!mounted || updated == null) return;
      setState(() {
        _orders = [
          for (final item in _orders)
            if (item.id != updated.id ||
                (_status == 'all' || _status == updated.status) &&
                    (!_exceptionsOnly || updated.status == 'cancelled'))
              item.id == updated.id ? updated : item,
        ];
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Order moved to ${_label(updated.status)}.')),
        );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _history(CampusOrder order) async {
    if (_working || _loading) return;
    setState(() {
      _working = true;
      _busyId = order.id;
    });
    try {
      final events = await _repository.history(await _token(), order.id);
      if (!mounted) return;
      setState(() => _busyId = null);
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
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(adminLoadFailureMessage(error, 'Order history')),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
          _busyId = null;
        });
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
    if (_working || _loading) return;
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
          onPressed: _loading || _working ? null : _clearFilters,
          icon: const Icon(Icons.filter_alt_off_outlined),
        ),
        IconButton(
          tooltip: 'Refresh orders',
          onPressed: _loading || _working ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading order management data',
              ),
            )
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(hasScrollBody: false, child: _errorState()),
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
                  enabled: !_working,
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
                      onPressed: _working ? null : _load,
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
                    'Include supplier rejections and cancellations.',
                  ),
                  value: _exceptionsOnly,
                  onChanged: _working
                      ? null
                      : (value) {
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
                'rejected',
              ]
              .map(
                (status) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(_label(status)),
                    selected: _status == status,
                    showCheckmark: false,
                    onSelected: _working
                        ? null
                        : (_) {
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
        onPressed: _working ? null : onPressed,
        icon: const Icon(Icons.calendar_today_outlined, size: 18),
        label: Text(
          date == null ? label : '${date.day}/${date.month}/${date.year}',
        ),
      );

  Widget _orderCard(CampusOrder order) {
    final busy = _busyId == order.id;
    final canAdvance =
        order.portions.isEmpty &&
        const [
          'placed',
          'accepted',
          'preparing',
          'ready',
        ].contains(order.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _statusChip(order.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${order.pickupLocation} • ${order.pickupSchedule}',
            style: const TextStyle(color: KartColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 4),
          OrderProgress(
            order,
            showActor: true,
            overrideAction: (part) => _overrideButton(order, part),
          ),
          Text(
            order.formattedTotal,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              SizedBox(
                height: 36,
                child: OutlinedButton.icon(
                  onPressed: _working ? null : () => _history(order),
                  icon: const Icon(Icons.history_rounded, size: 16),
                  label: const Text(
                    'History',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (canAdvance)
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: FilledButton.tonal(
                      onPressed: _working ? null : () => _advance(order),
                      child: busy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Updating order status',
                              ),
                            )
                          : Text(
                              'Move to ${_nextLabel(order.status)}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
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
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _statusColor(status).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        _label(status),
        style: TextStyle(
          color: _statusColor(status),
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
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

  Widget _errorState() {
    final isExpired = _error?.contains('session has expired') == true;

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
            ),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: isExpired
                  ? () async {
                      try {
                        await ClerkAuth.of(context, listen: false).signOut();
                        if (!mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const SignInScreen(),
                          ),
                          (route) => false,
                        );
                      } catch (error) {
                        debugPrint('CampusKart session cleanup failed: $error');
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Unable to sign out. Please try again.',
                              ),
                            ),
                          );
                        }
                      }
                    }
                  : _load,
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

  String _label(String value) => value
      .split('_')
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}
