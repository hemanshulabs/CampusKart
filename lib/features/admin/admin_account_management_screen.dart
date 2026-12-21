import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/admin/campus_managed_account.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import 'data/admin_account_repository.dart';
import '../auth/sign_in_screen.dart';

class AdminAccountManagementScreen extends StatefulWidget {
  const AdminAccountManagementScreen({
    super.key,
    this.repository,
    this.sessionToken,
  });

  final AdminAccountRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<AdminAccountManagementScreen> createState() =>
      _AdminAccountManagementScreenState();
}

class _AdminAccountManagementScreenState
    extends State<AdminAccountManagementScreen> {
  late final AdminAccountRepository _repository;
  bool _fetching = false;
  bool _editing = false;
  final TextEditingController _searchController = TextEditingController();
  List<CampusManagedAccount> _accounts = const [];
  String _statusFilter = 'all';
  String _query = '';
  String? _currentClerkUserId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AdminAccountRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAccounts());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _loadAccounts() async {
    if (!mounted || _fetching || _editing) return;
    _fetching = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await _token();
      final snapshot = await _repository.load(
        token,
        status: _statusFilter == 'all' ? null : _statusFilter,
      );
      if (!mounted) return;
      setState(() {
        _accounts = snapshot.accounts;
        _currentClerkUserId = snapshot.currentAccount.clerkUserId;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is CampusApiException
            ? switch (error.statusCode) {
                401 =>
                  'Your session has expired. Sign in again to manage accounts.',
                403 =>
                  'Account management access is unavailable. Contact the CampusKart administrator.',
                _ =>
                  'Account management is temporarily unavailable. Retry when the service is ready.',
              }
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart admin account management failed: $error');
    } finally {
      _fetching = false;
    }
  }

  List<CampusManagedAccount> get _visibleAccounts {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _accounts;
    return _accounts
        .where((account) {
          return account.label.toLowerCase().contains(query) ||
              (account.contactEmail?.toLowerCase().contains(query) ?? false) ||
              account.clerkUserId.toLowerCase().contains(query) ||
              (account.supplierId?.toLowerCase().contains(query) ?? false);
        })
        .toList(growable: false);
  }

  Future<void> _openEditor(CampusManagedAccount account) async {
    if (_editing || _loading || _error != null) return;
    if (account.clerkUserId == _currentClerkUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Administrators cannot change their own role or status.',
          ),
        ),
      );
      return;
    }

    var role = account.role;
    var status = account.status;
    var saving = false;
    String? sheetError;
    setState(() => _editing = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        builder: (sheetContext) => _AccountEditorContent(
          supplierId: account.supplierId,
          builder: (sheetContext, supplierController, reasonController) => StatefulBuilder(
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
                      Text(
                        'Update ${account.label}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Every update requires a recorded reason and is audited.',
                        style: const TextStyle(color: KartColors.muted),
                      ),
                      const SizedBox(height: 18),
                      DropdownButtonFormField<String>(
                        initialValue: role,
                        decoration: const InputDecoration(labelText: 'Role'),
                        items: const [
                          DropdownMenuItem(
                            value: 'staff',
                            child: Text('Staff'),
                          ),
                          DropdownMenuItem(
                            value: 'supplier',
                            child: Text('Supplier'),
                          ),
                          DropdownMenuItem(
                            value: 'administrator',
                            child: Text('Administrator'),
                          ),
                        ],
                        onChanged: saving
                            ? null
                            : (value) => setSheetState(() => role = value!),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: status,
                        decoration: const InputDecoration(
                          labelText: 'Access status',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'pending',
                            child: Text('Pending'),
                          ),
                          DropdownMenuItem(
                            value: 'active',
                            child: Text('Active'),
                          ),
                          DropdownMenuItem(
                            value: 'suspended',
                            child: Text('Suspended'),
                          ),
                          DropdownMenuItem(
                            value: 'deactivated',
                            child: Text('Deactivated'),
                          ),
                        ],
                        onChanged: saving
                            ? null
                            : (value) => setSheetState(() => status = value!),
                      ),
                      if (role == 'supplier') ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: supplierController,
                          enabled: !saving,
                          decoration: const InputDecoration(
                            labelText: 'Supplier ID',
                            helperText: 'Required for supplier accounts.',
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextField(
                        controller: reasonController,
                        enabled: !saving,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Reason',
                          helperText:
                              'At least 3 characters; stored in the audit record.',
                        ),
                      ),
                      if (sheetError != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 18),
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
                                    sheetError!,
                                    style: const TextStyle(
                                      color: KartColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    semanticsLabel: sheetError,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  final reason = reasonController.text.trim();
                                  final supplierId = supplierController.text
                                      .trim();
                                  if (reason.length < 3) {
                                    setSheetState(
                                      () => sheetError =
                                          'Enter a reason of at least 3 characters.',
                                    );
                                    return;
                                  }
                                  if (role == 'supplier' &&
                                      supplierId.isEmpty) {
                                    setSheetState(
                                      () => sheetError =
                                          'Supplier ID is required for supplier accounts.',
                                    );
                                    return;
                                  }
                                  setSheetState(() {
                                    saving = true;
                                    sheetError = null;
                                  });
                                  try {
                                    final updated = await _repository.update(
                                      await _token(),
                                      account.clerkUserId,
                                      role: role,
                                      status: status,
                                      supplierId: role == 'supplier'
                                          ? supplierId
                                          : null,
                                      reason: reason,
                                    );
                                    if (!mounted) return;
                                    setState(() {
                                      _accounts = [
                                        for (final item in _accounts)
                                          if (item.clerkUserId !=
                                                  updated.clerkUserId ||
                                              _statusFilter == 'all' ||
                                              updated.status == _statusFilter)
                                            item.clerkUserId ==
                                                    updated.clerkUserId
                                                ? updated
                                                : item,
                                      ];
                                    });
                                    if (sheetContext.mounted) {
                                      setSheetState(() => saving = false);
                                      // Allow the route's PopScope to rebuild before closing.
                                      await WidgetsBinding.instance.endOfFrame;
                                      if (!sheetContext.mounted) return;
                                      Navigator.pop(sheetContext);
                                    }
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(this.context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Account access updated.',
                                          ),
                                        ),
                                      );
                                  } on CampusApiException catch (error) {
                                    if (sheetContext.mounted) {
                                      setSheetState(() {
                                        saving = false;
                                        sheetError = error.message;
                                      });
                                    }
                                  } catch (error) {
                                    debugPrint(
                                      'CampusKart account update failed: $error',
                                    );
                                    if (sheetContext.mounted) {
                                      setSheetState(() {
                                        saving = false;
                                        sheetError =
                                            'Unable to confirm the account update. Your edits are retained; reconnect and retry.';
                                      });
                                    }
                                  }
                                },
                          child: saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    semanticsLabel: 'Saving audited change',
                                  ),
                                )
                              : const Text('Save audited change'),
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
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Account access'),
      backgroundColor: KartColors.surface,
      actions: [
        IconButton(
          tooltip: 'Refresh accounts',
          onPressed: _loading || _editing ? null : _loadAccounts,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _loadAccounts,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading account management data',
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
                _introCard(),
                const SizedBox(height: 14),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Search name, account ID, or supplier ID',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: KartColors.muted,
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
                _filters(),
                const SizedBox(height: 14),
                Text(
                  '${_visibleAccounts.length} account${_visibleAccounts.length == 1 ? '' : 's'}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                if (_visibleAccounts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 44),
                    child: Center(
                      child: Text('No accounts match this filter.'),
                    ),
                  )
                else
                  ..._visibleAccounts.map(_accountCard),
              ],
            ),
    ),
  );

  Widget _introCard() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KartColors.ink,
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Authorized access only',
          style: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Role and status changes are recorded on the server. You cannot change your own access.',
          style: TextStyle(color: Colors.white70, height: 1.35),
        ),
      ],
    ),
  );

  Widget _filters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: ['all', 'pending', 'active', 'suspended', 'deactivated']
          .map(
            (filter) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(_label(filter)),
                selected: filter == _statusFilter,
                showCheckmark: false,
                onSelected: _loading || _editing
                    ? null
                    : (_) {
                        setState(() => _statusFilter = filter);
                        _loadAccounts();
                      },
                selectedColor: KartColors.ink,
                backgroundColor: KartColors.canvas,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                labelStyle: TextStyle(
                  color: filter == _statusFilter
                      ? Colors.white
                      : KartColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          )
          .toList(growable: false),
    ),
  );

  Widget _accountCard(CampusManagedAccount account) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: KartColors.canvas,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _editing ? null : () => _openEditor(account),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: CircleAvatar(
              backgroundColor: KartColors.surface,
              child: Icon(
                _roleIcon(account.role),
                color: KartColors.ink,
                size: 20,
              ),
            ),
            title: Text(
              account.label,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${_label(account.role)} • ${account.supplierId ?? account.clerkUserId}${account.contactEmail == null ? '' : '\n${account.contactEmail}'}',
                style: const TextStyle(fontSize: 13),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            trailing: _statusChip(account.status),
          ),
        ),
      ),
    ),
  );

  Widget _statusChip(String status) => Semantics(
    label: 'Account status: ${_label(status)}',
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
                  : _loadAccounts,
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

  IconData _roleIcon(String role) => switch (role) {
    'supplier' => Icons.storefront_rounded,
    'administrator' => Icons.admin_panel_settings_outlined,
    _ => Icons.person_outline_rounded,
  };

  Color _statusColor(String status) => switch (status) {
    'active' => const Color(0xFF17634A),
    'pending' => const Color(0xFF9A6500),
    'suspended' => const Color(0xFF8D3C00),
    'deactivated' => KartColors.primary,
    _ => KartColors.muted,
  };

  String _label(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
}

/// Controllers live until the sheet is unmounted, including its closing animation.
class _AccountEditorContent extends StatefulWidget {
  const _AccountEditorContent({
    required this.supplierId,
    required this.builder,
  });

  final String? supplierId;
  final Widget Function(
    BuildContext,
    TextEditingController,
    TextEditingController,
  )
  builder;

  @override
  State<_AccountEditorContent> createState() => _AccountEditorContentState();
}

class _AccountEditorContentState extends State<_AccountEditorContent> {
  late final TextEditingController _supplierController;
  final TextEditingController _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _supplierController = TextEditingController(text: widget.supplierId);
  }

  @override
  void dispose() {
    _supplierController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _supplierController, _reasonController);
}
