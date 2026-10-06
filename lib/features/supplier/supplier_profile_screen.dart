import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_account.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import 'data/supplier_workspace_repository.dart';
import '../auth/get_started_screen.dart';
import '../auth/sign_in_screen.dart';

class SupplierProfileScreen extends StatefulWidget {
  const SupplierProfileScreen({
    super.key,
    this.repository,
    this.sessionToken,
    this.signOut,
  });

  final SupplierWorkspaceRepository? repository;
  final Future<String> Function()? sessionToken;
  final Future<void> Function()? signOut;

  @override
  State<SupplierProfileScreen> createState() => _SupplierProfileScreenState();
}

class _SupplierProfileScreenState extends State<SupplierProfileScreen> {
  late final SupplierWorkspaceRepository _repository;
  bool _fetching = false;
  bool _signingOut = false;
  CampusAccount? _account;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? SupplierWorkspaceRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAccount());
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _loadAccount() async {
    if (!mounted || _fetching || _signingOut) return;
    _fetching = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final account = await _repository.account(await _token());
      if (!mounted) return;
      if (account.role != CampusRole.supplier ||
          account.status != 'active' ||
          account.supplierId?.trim().isNotEmpty != true) {
        throw const CampusApiException(
          'Supplier access unavailable',
          statusCode: 403,
        );
      }
      setState(() {
        _account = account;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is CampusApiException
            ? switch (error.statusCode) {
                401 =>
                  'Your session has expired. Sign out and sign in again to view your supplier profile.',
                403 =>
                  'Supplier access is unavailable. Contact the CampusKart administrator.',
                _ =>
                  'Your supplier profile is temporarily unavailable. Retry when the service is ready.',
              }
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart supplier profile failed: $error');
    } finally {
      _fetching = false;
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      final signOut = widget.signOut;
      if (signOut != null) {
        await signOut();
      } else {
        await ClerkAuth.of(context, listen: false).signOut();
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const GetStartedScreen()),
        (route) => false,
      );
    } catch (error) {
      debugPrint('CampusKart supplier sign out failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to sign out. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Supplier profile'),
      backgroundColor: KartColors.surface,
      actions: [
        IconButton(
          tooltip: 'Refresh profile',
          onPressed: _loading || _signingOut ? null : _loadAccount,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _loadAccount,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading supplier profile',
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
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                _identityCard(_account!),
                const SizedBox(height: 20),
                _sectionTitle('Access and support'),
                const SizedBox(height: 8),
                _infoCard(
                  Icons.verified_user_outlined,
                  'Server-approved access',
                  'Your supplier role and account status are managed by CampusKart administrators.',
                ),
                const SizedBox(height: 8),
                _infoCard(
                  Icons.support_agent_rounded,
                  'Need help?',
                  'Contact the college administrator through the approved support channel and include your supplier ID.',
                ),
              ],
            ),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: OutlinedButton.icon(
          onPressed: _signingOut ? null : _signOut,
          icon: _signingOut
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Signing out',
                  ),
                )
              : const Icon(Icons.logout_rounded),
          label: Text(_signingOut ? 'Signing out...' : 'Sign out'),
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
                      if (_signingOut) return;
                      setState(() => _signingOut = true);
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
                      } finally {
                        if (mounted) setState(() => _signingOut = false);
                      }
                    }
                  : _loadAccount,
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

  Widget _identityCard(CampusAccount account) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KartColors.ink,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const CircleAvatar(
          radius: 24,
          backgroundColor: Colors.white,
          child: Icon(
            Icons.storefront_rounded,
            color: KartColors.ink,
            size: 26,
            semanticLabel: 'Supplier profile icon',
          ),
        ),
        const SizedBox(height: 12),
        Text(
          account.displayName?.trim().isNotEmpty == true
              ? account.displayName!
              : 'Approved supplier',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        _detailLine('Supplier ID', account.supplierId ?? 'Not assigned'),
        _detailLine('Account status', _label(account.status)),
      ],
    ),
  );

  Widget _detailLine(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(
      children: [
        Text('$label: ', style: const TextStyle(color: Colors.white70)),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _infoCard(IconData icon, String title, String body) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: KartColors.canvas,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: KartColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                body,
                style: const TextStyle(color: KartColors.muted, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _sectionTitle(String title) => Text(
    title,
    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
  );

  String _label(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
}
