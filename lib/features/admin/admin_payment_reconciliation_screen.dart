import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';
import '../../core/admin/campus_reconciliation_payment.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import 'data/admin_payment_repository.dart';

class AdminPaymentReconciliationScreen extends StatefulWidget {
  const AdminPaymentReconciliationScreen({super.key});
  @override
  State<AdminPaymentReconciliationScreen> createState() =>
      _AdminPaymentReconciliationScreenState();
}

class _AdminPaymentReconciliationScreenState
    extends State<AdminPaymentReconciliationScreen> {
  final _repository = AdminPaymentRepository();
  List<CampusReconciliationPayment> _records = const [];
  String _filter = 'all';
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<String> _token() async =>
      (await ClerkAuth.of(context, listen: false).sessionToken()).jwt;
  Future<void> _load() async {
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
        _error = 'Unable to load payment records.';
      });
      debugPrint('$error');
    }
  }

  Future<void> _edit(CampusReconciliationPayment record) async {
    var status = record.status;
    final reference = TextEditingController(text: record.reference);
    final reason = TextEditingController();
    var saving = false;
    final result = await showDialog<CampusReconciliationPayment>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Reconcile ${record.orderReference}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: status,
                decoration: const InputDecoration(labelText: 'Payment status'),
                items: const [
                  DropdownMenuItem(value: 'pending', child: Text('Pending')),
                  DropdownMenuItem(value: 'paid', child: Text('Paid')),
                  DropdownMenuItem(value: 'refunded', child: Text('Refunded')),
                  DropdownMenuItem(value: 'failed', child: Text('Failed')),
                ],
                onChanged: saving
                    ? null
                    : (value) => setDialogState(() => status = value!),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reference,
                enabled: !saving,
                decoration: const InputDecoration(
                  labelText: 'Settlement/reference',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reason,
                enabled: !saving,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Audit reason',
                  helperText: 'Required and recorded in audit log (min 3 chars).',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (reason.text.trim().length < 3) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter an audit reason.')),
                        );
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        final updated = await _repository.update(
                          await _token(),
                          record.orderId,
                          status: status,
                          reference: reference.text.trim(),
                          reason: reason.text.trim(),
                        );
                        if (context.mounted) {
                          Navigator.pop(context, updated);
                        }
                      } on CampusApiException catch (error) {
                        if (context.mounted) {
                          setDialogState(() => saving = false);
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(error.message)));
                        }
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'Saving payment record',
                      ),
                    )
                  : const Text('Save record'),
            ),
          ],
        ),
      ),
    );
    reference.dispose();
    reason.dispose();
    if (result != null && mounted) {
      setState(
        () => _records = [
          for (final item in _records)
            item.orderId == result.orderId ? result : item,
        ],
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.canvas,
    appBar: AppBar(
      title: const Text('Payment reconciliation'),
      actions: [
        IconButton(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading payment records'))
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
                onSelected: (_) {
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
        '${record.formattedTotal} • ${record.reference?.isNotEmpty == true ? record.reference : 'No reference'}',
      ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _chip(record.status),
          const SizedBox(height: 4),
          const Icon(Icons.edit_outlined, size: 18),
        ],
      ),
      onTap: () => _edit(record),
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
  Color _color(String status) => switch (status) {
    'paid' => const Color(0xFF17634A),
    'refunded' => const Color(0xFF9A6500),
    'failed' => KartColors.primary,
    _ => KartColors.muted,
  };
  String _label(String value) =>
      '${value[0].toUpperCase()}${value.substring(1)}';
}
