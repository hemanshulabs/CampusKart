import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';
import '../../core/admin/campus_reconciliation_payment.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import 'data/admin_payment_repository.dart';
import '../auth/sign_in_screen.dart';

class AdminPaymentReconciliationScreen extends StatefulWidget {
  const AdminPaymentReconciliationScreen({
    super.key,
    this.repository,
    this.sessionToken,
  });

  final AdminPaymentRepository? repository;
  final Future<String> Function()? sessionToken;
  @override
  State<AdminPaymentReconciliationScreen> createState() =>
      _AdminPaymentReconciliationScreenState();
}

class _AdminPaymentReconciliationScreenState
    extends State<AdminPaymentReconciliationScreen> {
  late final AdminPaymentRepository _repository;
  bool _fetching = false;
  bool _editing = false;
  List<CampusReconciliationPayment> _records = const [];
  String _filter = 'all';
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AdminPaymentRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _load() async {
    if (!mounted || _fetching || _editing) return;
    _fetching = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final records = await _repository.list(
        await _token(),
        status: _filter == 'all' ? null : _filter,
      );
      if (!mounted) return;
      setState(() {
        _records = records;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is CampusApiException
            ? switch (error.statusCode) {
                401 =>
                  'Your session has expired. Sign in again to reconcile payments.',
                403 =>
                  'Payment reconciliation access is unavailable. Contact the CampusKart administrator.',
                _ =>
                  'Payment records are temporarily unavailable. Retry when the service is ready.',
              }
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart payment records failed: $error');
    } finally {
      _fetching = false;
    }
  }

  Future<void> _edit(CampusReconciliationPayment record) async {
    if (record.method == 'razorpay') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Razorpay test payment: use the provider dashboard for refunds, then refresh payment status.',
          ),
        ),
      );
      return;
    }
    if (_loading || _editing || _error != null) return;
    setState(() => _editing = true);
    try {
      final result = await showDialog<CampusReconciliationPayment>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _PaymentEditor(
          record: record,
          repository: _repository,
          sessionToken: _token,
        ),
      );
      if (result == null || !mounted) return;
      setState(
        () => _records = [
          for (final item in _records)
            if (item.orderId != result.orderId ||
                _filter == 'all' ||
                result.status == _filter)
              item.orderId == result.orderId ? result : item,
        ],
      );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Payment record updated.')),
        );
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.canvas,
    appBar: AppBar(
      title: const Text('Payment reconciliation'),
      actions: [
        IconButton(
          tooltip: 'Refresh payment records',
          onPressed: _loading || _editing ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading payment records',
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
              padding: const EdgeInsets.all(16),
              children: [
                _intro(),
                const SizedBox(height: 12),
                _filters(),
                const SizedBox(height: 12),
                if (_records.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text('No payment records match this filter.'),
                    ),
                  )
                else
                  ..._records.map(_card),
              ],
            ),
    ),
  );
  Widget _intro() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KartColors.ink,
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pay-at-pickup reconciliation',
          style: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Record settlement or refunds without collecting card details.',
          style: TextStyle(color: Colors.white70),
        ),
      ],
    ),
  );
  Widget _filters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: ['all', 'pending', 'paid', 'refunded', 'failed']
          .map(
            (filter) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(_label(filter)),
                selected: _filter == filter,
                showCheckmark: false,
                onSelected: _loading || _editing
                    ? null
                    : (_) {
                        setState(() => _filter = filter);
                        _load();
                      },
              ),
            ),
          )
          .toList(),
    ),
  );
  Widget _card(CampusReconciliationPayment record) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      title: Text(
        record.orderReference,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        '${record.formattedTotal} • ${record.reference?.isNotEmpty == true ? record.reference : 'No reference'}'
        "${record.method == 'razorpay' && record.status == 'paid' && record.orderStatus == 'cancelled' ? '\nRefund review required' : ''}",
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _chip(record.status),
          const SizedBox(width: 4),
          Icon(
            record.method == 'razorpay'
                ? Icons.verified_outlined
                : Icons.edit_outlined,
            size: 18,
          ),
        ],
      ),
      onTap: _editing ? null : () => _edit(record),
    ),
  );
  Widget _chip(String status) => Semantics(
    label: 'Payment status: ${_label(status)}',
    child: Chip(
      label: Text(_label(status)),
      backgroundColor: _color(status).withValues(alpha: .12),
      labelStyle: TextStyle(color: _color(status), fontWeight: FontWeight.w700),
    ),
  );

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

  Color _color(String status) => switch (status) {
    'paid' => const Color(0xFF17634A),
    'refunded' => const Color(0xFF9A6500),
    'failed' => KartColors.primary,
    _ => KartColors.muted,
  };
  String _label(String value) =>
      '${value[0].toUpperCase()}${value.substring(1)}';
}

class _PaymentEditor extends StatefulWidget {
  const _PaymentEditor({
    required this.record,
    required this.repository,
    required this.sessionToken,
  });
  final CampusReconciliationPayment record;
  final AdminPaymentRepository repository;
  final Future<String> Function() sessionToken;

  @override
  State<_PaymentEditor> createState() => _PaymentEditorState();
}

class _PaymentEditorState extends State<_PaymentEditor> {
  late String _status;
  late final TextEditingController _reference;
  final _reason = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _status = widget.record.status;
    _reference = TextEditingController(text: widget.record.reference);
  }

  @override
  void dispose() {
    _reference.dispose();
    _reason.dispose();
    super.dispose();
  }

  String? _error;

  Future<void> _save() async {
    if (_saving) return;
    final reason = _reason.text.trim();
    final reference = _reference.text.trim();
    if (reason.length < 3) {
      setState(() => _error = 'Enter an audit reason (min 3 characters).');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await widget.repository.update(
        await widget.sessionToken(),
        widget.record.orderId,
        status: _status,
        reference: reference,
        reason: reason,
      );
      if (!mounted) return;
      setState(() => _saving = false);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.pop(context, updated);
    } catch (error) {
      debugPrint('CampusKart payment update failed: $error');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is CampusApiException
            ? error.message
            : 'Unable to confirm the payment update. Your edits are retained; reconnect and retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text('Reconcile ${widget.record.orderReference}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Payment status'),
              items: const [
                DropdownMenuItem(value: 'pending', child: Text('Pending')),
                DropdownMenuItem(value: 'paid', child: Text('Paid')),
                DropdownMenuItem(value: 'refunded', child: Text('Refunded')),
                DropdownMenuItem(value: 'failed', child: Text('Failed')),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _status = value!),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reference,
              enabled: !_saving,
              decoration: const InputDecoration(
                labelText: 'Settlement/reference',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              enabled: !_saving,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Audit reason',
                helperText: 'Required and recorded in audit log (min 3 chars).',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: KartColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: KartColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: KartColors.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                          semanticsLabel: _error,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Saving payment record',
                  ),
                )
              : const Text('Save record'),
        ),
      ],
    ),
  );
}
