import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/admin/campus_supplier_organization.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import 'data/admin_supplier_repository.dart';

class AdminSupplierManagementScreen extends StatefulWidget {
  const AdminSupplierManagementScreen({super.key});

  @override
  State<AdminSupplierManagementScreen> createState() =>
      _AdminSupplierManagementScreenState();
}

class _AdminSupplierManagementScreenState
    extends State<AdminSupplierManagementScreen> {
  final AdminSupplierRepository _repository = AdminSupplierRepository();
  List<CampusSupplierOrganization> _suppliers = const [];
  String _filter = 'all';
  bool _loading = true;
  String? _error;
  String? _busyId;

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
      final suppliers = await _repository.list(
        await _token(),
        status: _filter == 'all' ? null : _filter,
      );
      if (!mounted) return;
      setState(() {
        _suppliers = suppliers;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load supplier approvals.';
      });
      debugPrint('CampusKart supplier management failed: $error');
    }
  }

  Future<void> _register() async {
    final name = TextEditingController();
    final contactName = TextEditingController();
    final contactEmail = TextEditingController();
    final reason = TextEditingController();
    var saving = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Register supplier organization',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'New organizations remain pending until an administrator verifies and approves them.',
                  style: TextStyle(color: KartColors.muted),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: name,
                  enabled: !saving,
                  decoration: const InputDecoration(
                    labelText: 'Organization name',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: contactName,
                  enabled: !saving,
                  decoration: const InputDecoration(
                    labelText: 'Approved contact name',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: contactEmail,
                  enabled: !saving,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Approved contact email',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reason,
                  enabled: !saving,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Verification reason',
                    helperText:
                        'At least 3 characters; stored in the audit record.',
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            if (name.text.trim().length < 2 ||
                                reason.text.trim().length < 3) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Enter an organization name and verification reason.',
                                  ),
                                ),
                              );
                              return;
                            }
                            setSheetState(() => saving = true);
                            try {
                              final created = await _repository.register(
                                await _token(),
                                name: name.text.trim(),
                                contactName: contactName.text.trim(),
                                contactEmail: contactEmail.text.trim(),
                                reason: reason.text.trim(),
                              );
                              if (!mounted) return;
                              setState(() {
                                if (_filter == 'all' ||
                                    _filter == created.status) {
                                  _suppliers = [..._suppliers, created]
                                    ..sort((a, b) => a.name.compareTo(b.name));
                                }
                              });
                              if (sheetContext.mounted) {
                                Navigator.pop(sheetContext);
                              }
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Supplier organization registered for review.',
                                  ),
                                ),
                              );
                            } on CampusApiException catch (error) {
                              if (sheetContext.mounted) {
                                setSheetState(() => saving = false);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(error.message)),
                                );
                              }
                            }
                          },
                    child: saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Registering pending supplier',
                            ),
                          )
                        : const Text('Register pending supplier'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    name.dispose();
    contactName.dispose();
    contactEmail.dispose();
    reason.dispose();
  }

  Future<void> _updateStatus(
    CampusSupplierOrganization supplier,
    String nextStatus,
  ) async {
    final reason = TextEditingController();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('${_label(nextStatus)} ${supplier.name}?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nextStatus == 'suspended'
                    ? 'This suspends linked supplier accounts. Re-approval does not automatically restore individual account access.'
                    : 'Confirm that the organization and contact have been verified.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reason,
                enabled: !saving,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Audit reason'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (reason.text.trim().length < 3) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Enter an audit reason.'),
                          ),
                        );
                        return;
                      }
                      setDialogState(() => saving = true);
                      setState(() => _busyId = supplier.id);
                      try {
                        final updated = await _repository.setStatus(
                          await _token(),
                          supplier.id,
                          status: nextStatus,
                          reason: reason.text.trim(),
                        );
                        if (!mounted) return;
                        setState(() {
                          _busyId = null;
                          if (_filter != 'all' && _filter != updated.status) {
                            _suppliers = _suppliers
                                .where((item) => item.id != updated.id)
                                .toList();
                          } else {
                            _suppliers = [
                              for (final item in _suppliers)
                                item.id == updated.id ? updated : item,
                            ];
                          }
                        });
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Supplier ${_label(nextStatus).toLowerCase()}.',
                            ),
                          ),
                        );
                      } on CampusApiException catch (error) {
                        if (mounted) setState(() => _busyId = null);
                        if (dialogContext.mounted) {
                          setDialogState(() => saving = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(error.message)),
                          );
                        }
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'Updating supplier status',
                      ),
                    )
                  : Text(_label(nextStatus)),
            ),
          ],
        ),
      ),
    );
    reason.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Supplier approvals'),
      backgroundColor: KartColors.surface,
      actions: [
        IconButton(
          tooltip: 'Refresh suppliers',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _loading ? null : _register,
      icon: const Icon(Icons.add_business_outlined),
      label: const Text('Register supplier'),
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading supplier management data'))
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _errorState(),
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
              children: [
                _intro(),
                const SizedBox(height: 12),
                _filters(),
                const SizedBox(height: 14),
                if (_suppliers.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text('No supplier organizations found.'),
                    ),
                  )
                else
                  ..._suppliers.map(_supplierCard),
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
          'Supplier control desk',
          style: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Verify organizations before approval. Suspending an organization suspends linked supplier accounts.',
          style: TextStyle(color: Colors.white70, height: 1.35),
        ),
      ],
    ),
  );

  Widget _filters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: ['all', 'pending', 'active', 'suspended']
          .map(
            (filter) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(_label(filter)),
                selected: filter == _filter,
                showCheckmark: false,
                onSelected: (_) {
                  setState(() => _filter = filter);
                  _load();
                },
                selectedColor: KartColors.ink,
                backgroundColor: KartColors.canvas,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                labelStyle: TextStyle(
                  color: filter == _filter ? Colors.white : KartColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          )
          .toList(growable: false),
    ),
  );

  Widget _supplierCard(CampusSupplierOrganization supplier) {
    final busy = _busyId == supplier.id;
    final nextStatus = switch (supplier.status) {
      'pending' => 'active',
      'active' => 'suspended',
      'suspended' => 'active',
      _ => null,
    };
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
                  supplier.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _statusChip(supplier.status),
            ],
          ),
          const SizedBox(height: 8),
          if (supplier.contactName?.isNotEmpty == true)
            Text(
              supplier.contactName!,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          if (supplier.contactEmail?.isNotEmpty == true)
            Text(
              supplier.contactEmail!,
              style: const TextStyle(color: KartColors.muted),
            ),
          const SizedBox(height: 6),
          Text(
            '${supplier.memberCount} supplier account${supplier.memberCount == 1 ? '' : 's'} • ID ${supplier.id}',
            style: const TextStyle(color: KartColors.muted, fontSize: 12),
          ),
          if (nextStatus != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: busy
                    ? null
                    : () => _updateStatus(supplier, nextStatus),
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Updating organization',
                        ),
                      )
                    : Text(_actionLabel(supplier.status)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusChip(String status) => Semantics(
    label: 'Supplier status: ${_label(status)}',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _statusColor(status).withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        _label(status),
        style: TextStyle(
          color: _statusColor(status),
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );

  Widget _errorState() => Center(
    child: FilledButton.tonalIcon(
      onPressed: _load,
      icon: const Icon(Icons.refresh_rounded),
      label: Text(_error!),
    ),
  );

  Color _statusColor(String status) => switch (status) {
    'active' => const Color(0xFF17634A),
    'pending' => const Color(0xFF9A6500),
    'suspended' => KartColors.primary,
    _ => KartColors.muted,
  };

  String _actionLabel(String status) => switch (status) {
    'pending' => 'Approve organization',
    'active' => 'Suspend organization',
    'suspended' => 'Re-approve organization',
    _ => 'Update organization',
  };

  String _label(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
}
