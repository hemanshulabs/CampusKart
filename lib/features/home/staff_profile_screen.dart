import 'package:flutter/material.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import '../../core/auth/campus_account.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/notifications/push_notifications.dart';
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to sign out. Please retry.')),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(
        title: const Text(
          'My Profile',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 20,
            letterSpacing: -0.5,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadAccount,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const CircleAvatar(
                radius: 40,
                backgroundColor: KartColors.canvas,
                child: Icon(
                  Icons.person_rounded,
                  size: 40,
                  color: KartColors.muted,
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
                    Text(_error!, textAlign: TextAlign.center),
                    FilledButton.tonalIcon(
                      onPressed: _signingOut
                          ? null
                          : _expired
                          ? _signOut
                          : _loadAccount,
                      icon: Icon(
                        _expired ? Icons.login : Icons.refresh_rounded,
                      ),
                      label: Text(_expired ? 'Sign in' : 'Retry'),
                    ),
                  ],
                )
              else if (_account case final account?) ...[
                Builder(
                  builder: (context) {
                    // A supplied token reader is used by provider-free tests.
                    // Role and access status always come from the API account.
                    final user = widget.sessionToken == null
                        ? ClerkAuth.of(context).user
                        : null;
                    final primaryEmail =
                        user?.emailAddresses?.isNotEmpty == true
                        ? user!.emailAddresses!.first.emailAddress
                        : null;
                    final clerkName =
                        '${user?.firstName ?? ''} ${user?.lastName ?? ''}'
                            .trim();
                    final serverName = account.displayName?.trim() ?? '';
                    final displayName = serverName.isNotEmpty
                        ? serverName
                        : clerkName.isNotEmpty
                        ? clerkName
                        : 'Staff member';

                    return Column(
                      children: [
                        Semantics(
                          label: 'Account name: $displayName',
                          child: Text(
                            displayName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Semantics(
                          label: primaryEmail != null
                              ? 'Account email: $primaryEmail'
                              : 'Account details managed by college',
                          child: Text(
                            primaryEmail ??
                                'Account details are managed by the college',
                            style: const TextStyle(
                              fontSize: 14,
                              color: KartColors.muted,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Semantics(
                  label:
                      'Access status: ${account.role == CampusRole.staff && account.status == 'active' ? 'Approved Staff' : 'Access needs review'}',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F3EF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      account.role == CampusRole.staff &&
                              account.status == 'active'
                          ? 'Approved Staff'
                          : 'Access needs review',
                      style: const TextStyle(
                        color: Color(0xFF17634A),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 32),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: KartColors.line),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _buildSettingsRow(
                      Icons.notifications_none_rounded,
                      'Notification Preferences',
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const NotificationsScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(color: KartColors.line, height: 1),
                    _buildSettingsRow(
                      Icons.help_outline_rounded,
                      'Help & Support',
                      () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const HelpSupportScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(color: KartColors.line, height: 1),
                    _buildSettingsRow(
                      Icons.description_outlined,
                      'Terms & Privacy',
                      () {},
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: _signingOut ? null : _signOut,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: KartColors.primary,
                    side: const BorderSide(
                      color: KartColors.primary,
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Sign Out',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsRow(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: const BoxDecoration(
          color: KartColors.canvas,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: KartColors.ink),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      trailing: const Icon(
        Icons.keyboard_arrow_right_rounded,
        color: KartColors.muted,
      ),
      onTap: _account == null || _signingOut ? null : onTap,
    );
  }
}
