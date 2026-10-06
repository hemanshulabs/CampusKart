import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/admin/campus_supplier_organization.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import 'data/admin_supplier_repository.dart';
import '../auth/sign_in_screen.dart';

class AdminSupplierManagementScreen extends StatefulWidget {
  const AdminSupplierManagementScreen({
    super.key,
    this.repository,
    this.sessionToken,
  });

  final AdminSupplierRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<AdminSupplierManagementScreen> createState() =>
      _AdminSupplierManagementScreenState();
}

class _AdminSupplierManagementScreenState
    extends State<AdminSupplierManagementScreen> {
  late final AdminSupplierRepository _repository;
  bool _fetching = false;
  bool _working = false;
  List<CampusSupplierOrganization> _suppliers = const [];
  String _filter = 'all';
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AdminSupplierRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _load() async {
    if (!mounted || _fetching || _working) return;
    _fetching = true;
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
        _error = error is CampusApiException
            ? switch (error.statusCode) {
                401 =>
                  'Your session has expired. Sign in again to manage suppliers.',
                403 =>
                  'Supplier management access is unavailable. Contact the CampusKart administrator.',
                _ =>
                  'Supplier approvals are temporarily unavailable. Retry when the service is ready.',
              }
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart supplier management failed: $error');
    } finally {
      _fetching = false;
    }
  }

  Future<void> _register() async {
    if (_loading || _working || _error != null) return;
    var saving = false;
    setState(() => _working = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        builder: (sheetContext) => _SupplierFormFields(
          count: 4,
          builder: (sheetContext, fields) {
            final name = fields[0];
            final contactName = fields[1];
            final contactEmail = fields[2];
            final reason = fields[3];
            return StatefulBuilder(
              builder: (context, setSheetState) => PopScope(
                canPop: !saving,
                child: Padding(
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
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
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
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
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
                                      final created = await _repository
                                          .register(
                                            await _token(),
                                            name: name.text.trim(),
                                            contactName: contactName.text
                                                .trim(),
                                            contactEmail: contactEmail.text
                                                .trim(),
                                            reason: reason.text.trim(),
                                          );
                                      if (!mounted) return;
                                      setState(() {
                                        if (_filter == 'all' ||
                                            _filter == created.status) {
                                          _suppliers = [..._suppliers, created]
                                            ..sort(
                                              (a, b) =>
                                                  a.name.compareTo(b.name),
                                            );
                                        }
                                      });
                                      if (sheetContext.mounted) {
                                        await _closeForm(
                                          sheetContext,
                                          () => setSheetState(
                                            () => saving = false,
                                          ),
                                        );
                                      }
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(this.context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Supplier organization registered for review.',
                                            ),
                                          ),
                                        );
                                    } on CampusApiException catch (error) {
                                      if (sheetContext.mounted) {
                                        setSheetState(() => saving = false);
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(error.message),
                                          ),
                                        );
                                      }
                                    } catch (error) {
                                      debugPrint(
                                        'CampusKart supplier registration failed: $error',
                                      );
                                      if (sheetContext.mounted) {
                                        setSheetState(() => saving = false);
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Unable to confirm registration. Your draft is retained; refresh the supplier list before submitting again.',
                                            ),
                                          ),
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
                                      semanticsLabel:
                                          'Registering pending supplier',
                                    ),
                                  )
                                : const Text('Register pending supplier'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: saving
                              ? null
                              : () => Navigator.pop(sheetContext),
                          child: const Text('Cancel'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _updateStatus(
    CampusSupplierOrganization supplier,
    String nextStatus,
  ) async {
    if (_loading || _working || _error != null) return;
    var saving = false;
    setState(() => _working = true);
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => _SupplierFormFields(
          count: 1,
          builder: (dialogContext, fields) {
            final reason = fields.single;
            return StatefulBuilder(
              builder: (context, setDialogState) => PopScope(
                canPop: !saving,
                child: AlertDialog(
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
                        decoration: const InputDecoration(
                          labelText: 'Audit reason',
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: saving
                          ? null
                          : () => Navigator.pop(dialogContext),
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
                                  if (_filter != 'all' &&
                                      _filter != updated.status) {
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
                                if (dialogContext.mounted) {
                                  await _closeForm(
                                    dialogContext,
                                    () => setDialogState(() => saving = false),
                                  );
                                }
                                if (!mounted) return;
                                ScaffoldMessenger.of(this.context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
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
                              } catch (error) {
                                debugPrint(
                                  'CampusKart supplier status update failed: $error',
                                );
                                if (mounted) setState(() => _busyId = null);
                                if (dialogContext.mounted) {
                                  setDialogState(() => saving = false);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Unable to confirm the supplier update. Your reason is retained; reconnect and retry.',
                                      ),
                                    ),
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
          },
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
          _busyId = null;
        });
      }
    }
  }

  Future<void> _closeForm(
    BuildContext formContext,
    VoidCallback release,
  ) async {
    release();
    await WidgetsBinding.instance.endOfFrame;
    if (formContext.mounted) Navigator.pop(formContext);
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
          onPressed: _loading || _working ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _loading || _working || _error != null ? null : _register,
      icon: const Icon(Icons.add_business_outlined),
      label: const Text('Register supplier'),
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading supplier management data',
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
                onSelected: _loading || _working
                    ? null
                    : (_) {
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: KartColors.canvas,
        borderRadius: BorderRadius.circular(12),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _statusChip(supplier.status),
            ],
          ),
          const SizedBox(height: 4),
          if (supplier.contactName?.isNotEmpty == true)
            Text(
              supplier.contactName!,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          if (supplier.contactEmail?.isNotEmpty == true)
            Text(
              supplier.contactEmail!,
              style: const TextStyle(color: KartColors.muted, fontSize: 13),
            ),
          const SizedBox(height: 4),
          Text(
            '${supplier.memberCount} supplier account${supplier.memberCount == 1 ? '' : 's'} • ID ${supplier.id}',
            style: const TextStyle(color: KartColors.muted, fontSize: 12),
          ),
          if (nextStatus != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: FilledButton.tonal(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: _working
                    ? null
                    : () => _updateStatus(supplier, nextStatus),
                child: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _statusColor(status).withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        _label(status),
        style: TextStyle(
          color: _statusColor(status),
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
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

/// Keep controllers alive through dialog/sheet closing animations.
class _SupplierFormFields extends StatefulWidget {
  const _SupplierFormFields({required this.count, required this.builder});
  final int count;
  final Widget Function(BuildContext, List<TextEditingController>) builder;

  @override
  State<_SupplierFormFields> createState() => _SupplierFormFieldsState();
}

class _SupplierFormFieldsState extends State<_SupplierFormFields> {
  late final List<TextEditingController> _fields;

  @override
  void initState() {
    super.initState();
    _fields = List.generate(widget.count, (_) => TextEditingController());
  }

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _fields);
}
