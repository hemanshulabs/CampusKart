import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_account.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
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
    backgroundColor: KartColors.canvas,
    appBar: AppBar(
      title: const Text('Supplier profile'),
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
                  'Approved supplier access',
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

  Widget _identityCard(CampusAccount account) => KartCard(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: KartColors.subtle,
                borderRadius: BorderRadius.circular(KartRadii.md),
              ),
              child: const Icon(
                Icons.storefront_rounded,
                color: KartColors.ink,
                size: 24,
                semanticLabel: 'Supplier profile icon',
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    account.displayName?.trim().isNotEmpty == true
                        ? account.displayName!
                        : 'Approved supplier',
                    style: const TextStyle(
                      color: KartColors.ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  KartStatusBadge(
                    label: _label(account.status),
                    tone: account.status == 'active'
                        ? KartTone.success
                        : KartTone.warning,
                  ),
                ],
              ),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Divider(),
        ),
        KartInfoRow(
          label: 'Supplier ID',
          value: account.supplierId ?? 'Not assigned',
        ),
      ],
    ),
  );

  Widget _infoCard(IconData icon, String title, String body) => KartCard(
    padding: const EdgeInsets.all(14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: KartColors.primarySoft,
            borderRadius: BorderRadius.circular(KartRadii.sm),
          ),
          child: Icon(icon, color: KartColors.primary, size: 19),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                body,
                style: const TextStyle(
                  color: KartColors.muted,
                  fontSize: 13,
                  height: 1.4,
                ),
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
