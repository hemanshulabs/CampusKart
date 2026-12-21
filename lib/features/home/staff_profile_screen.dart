import 'package:flutter/material.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import '../../core/auth/campus_account.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/notifications/push_notifications.dart';
import '../../core/widgets/kart_ui.dart';
import '../auth/data/campus_account_repository.dart';
import '../auth/sign_in_screen.dart';
import '../orders/help_support_screen.dart';
import 'notifications_screen.dart';

class StaffProfileScreen extends StatefulWidget {
  const StaffProfileScreen({
    super.key,
    this.accountRepository,
    this.sessionToken,
  });

  final CampusAccountRepository? accountRepository;
  final Future<String> Function()? sessionToken;

  @override
  State<StaffProfileScreen> createState() => _StaffProfileScreenState();
}

class _StaffProfileScreenState extends State<StaffProfileScreen> {
  late final _repository =
      widget.accountRepository ?? CampusAccountRepository();
  CampusAccount? _account;
  bool _loading = false;
  bool _expired = false;
  bool _signingOut = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAccount());
  }

  Future<void> _loadAccount() async {
    if (!mounted || _loading || _signingOut) return;
    setState(() {
      _expired = false;
      _loading = true;
      _error = null;
    });
    try {
      final tokenReader = widget.sessionToken;
      final auth = tokenReader == null
          ? ClerkAuth.of(context, listen: false)
          : null;
      final token = tokenReader != null
          ? await tokenReader()
          : (await auth!.sessionToken()).jwt;
      final account = await _repository.current(token);
      if (!mounted) return;
      setState(() => _account = account);
    } catch (error) {
      debugPrint('CampusKart staff profile failed: $error');
      if (mounted) {
        setState(() {
          _account = null;
          _expired = error is CampusApiException && error.statusCode == 401;
          _error = error is CampusApiException
              ? switch (error.statusCode) {
                  401 =>
                    'Your session has expired. Sign in again to view your profile.',
                  403 =>
                    'Staff access is unavailable. Contact the CampusKart administrator.',
                  _ =>
                    'Account details are temporarily unavailable. Please retry.',
                }
              : 'Unable to connect. Check your network and retry.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      final auth = ClerkAuth.of(context, listen: false);
      await PushNotifications.instance.stop().timeout(
        const Duration(seconds: 3),
        onTimeout: () {},
      );
      await auth.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const SignInScreen()),
        (route) => false,
      );
    } catch (_) {
      if (mounted) {
        KartToast.error(context, 'Unable to sign out. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.canvas,
      appBar: AppBar(title: const Text('My Profile')),
      body: RefreshIndicator(
        onRefresh: _loadAccount,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Builder(
                builder: (context) {
                  // Role and access status always come from the account.
                  final user = widget.sessionToken == null
                      ? ClerkAuth.of(context).user
                      : null;
                  final primaryEmail = user?.emailAddresses?.isNotEmpty == true
                      ? user!.emailAddresses!.first.emailAddress
                      : null;
                  final clerkName =
                      '${user?.firstName ?? ''} ${user?.lastName ?? ''}'.trim();
                  final serverName = _account?.displayName?.trim() ?? '';
                  final displayName = serverName.isNotEmpty
                      ? serverName
                      : clerkName.isNotEmpty
                      ? clerkName
                      : 'Staff member';
                  final initials = _initialsFor(displayName);

                  return KartCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: KartColors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: _account == null
                              ? const Icon(
                                  Icons.person_rounded,
                                  size: 32,
                                  color: KartColors.primary,
                                )
                              : Text(
                                  initials,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: KartColors.primary,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 12),
                        if (_loading)
                          const CircularProgressIndicator(
                            semanticsLabel: 'Loading staff account',
                          )
                        else if (_error != null)
                          Column(
                            children: [
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: KartColors.muted,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.tonalIcon(
                                onPressed: _signingOut
                                    ? null
                                    : _expired
                                    ? _signOut
                                    : _loadAccount,
                                icon: Icon(
                                  _expired
                                      ? Icons.login_rounded
                                      : Icons.refresh_rounded,
                                ),
                                label: Text(_expired ? 'Sign in' : 'Retry'),
                              ),
                            ],
                          )
                        else if (_account case final account?) ...[
                          Semantics(
                            label: 'Account name: $displayName',
                            child: Text(
                              displayName,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.35,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Semantics(
                            label: primaryEmail != null
                                ? 'Account email: $primaryEmail'
                                : 'Account details managed by college',
                            child: Text(
                              primaryEmail ??
                                  'Account details are managed by the college',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: KartColors.muted,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          KartStatusBadge(
                            label:
                                account.role == CampusRole.staff &&
                                    account.status == 'active'
                                ? 'Approved Staff'
                                : 'Access needs review',
                            semanticLabel:
                                'Access status: ${account.role == CampusRole.staff && account.status == 'active' ? 'Approved Staff' : 'Access needs review'}',
                            tone:
                                account.role == CampusRole.staff &&
                                    account.status == 'active'
                                ? KartTone.success
                                : KartTone.warning,
                            icon:
                                account.role == CampusRole.staff &&
                                    account.status == 'active'
                                ? Icons.verified_user_outlined
                                : Icons.info_outline_rounded,
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'ACCOUNT & SUPPORT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: KartColors.muted,
                  ),
                ),
              ),
              KartCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _buildSettingsRow(
                      Icons.notifications_none_rounded,
                      'Notification Preferences',
                      'Manage order updates and alerts',
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const NotificationsScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(indent: 64),
                    _buildSettingsRow(
                      Icons.help_outline_rounded,
                      'Help & Support',
                      'Report an issue with an order',
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const HelpSupportScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(indent: 64),
                    _buildSettingsRow(
                      Icons.description_outlined,
                      'Terms & Privacy',
                      'Campus shopping guidelines',
                      () {
                        KartToast.info(
                          context,
                          'Campus shopping terms are managed by K. K. Wagh College.',
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _signingOut ? null : _signOut,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: KartColors.primary,
                    side: const BorderSide(
                      color: KartColors.primary,
                      width: 1.2,
                    ),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Sign Out'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _initialsFor(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'SM';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Widget _buildSettingsRow(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: KartColors.subtle,
          borderRadius: BorderRadius.circular(KartRadii.sm),
        ),
        child: Icon(icon, color: KartColors.ink, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: KartColors.muted),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: KartColors.muted,
        size: 20,
      ),
      onTap: _account == null || _signingOut ? null : onTap,
    );
  }
}
