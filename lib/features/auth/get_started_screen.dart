import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import 'admin_sign_in_screen.dart';
import 'registration_screen.dart';
import 'sign_in_screen.dart';
import 'supplier_access_screen.dart';

class GetStartedScreen extends StatelessWidget {
  const GetStartedScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.local_mall_outlined,
                            color: KartColors.primary,
                            size: 28,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'CampusKart',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -.9,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Spacer(flex: 2),
                      const SizedBox(height: 44),
                      const Text(
                        'K. K. WAGH COLLEGE',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.6,
                          color: KartColors.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Sign in',
                        style: TextStyle(
                          fontSize: 38,
                          letterSpacing: -1.5,
                          height: 1.12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Choose your workspace to continue.',
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: KartColors.muted,
                        ),
                      ),
                      const SizedBox(height: 28),
                      _WorkspaceRow(
                        label: 'Staff',
                        description: 'Shop and track orders',
                        icon: Icons.badge_outlined,
                        primary: true,
                        onTap: () => _open(context, const SignInScreen()),
                      ),
                      const SizedBox(height: 12),
                      _WorkspaceRow(
                        label: 'Supplier',
                        description: 'Manage products and orders',
                        icon: Icons.storefront_outlined,
                        onTap: () =>
                            _open(context, const SupplierAccessScreen()),
                      ),
                      const SizedBox(height: 12),
                      _WorkspaceRow(
                        label: 'Administrator',
                        description: 'Review accounts and operations',
                        icon: Icons.admin_panel_settings_outlined,
                        onTap: () => _open(context, const AdminSignInScreen()),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: TextButton(
                          onPressed: () =>
                              _open(context, const RegistrationScreen()),
                          child: const Text(
                            'Register as staff or supplier',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const Spacer(flex: 3),
                      const SizedBox(height: 28),
                      const Divider(height: 1),
                      const SizedBox(height: 18),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.lock_outline,
                            size: 15,
                            color: KartColors.muted,
                          ),
                          SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              'Access is limited to approved accounts.',
                              style: TextStyle(
                                fontSize: 12,
                                color: KartColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _WorkspaceRow extends StatelessWidget {
  const _WorkspaceRow({
    required this.label,
    required this.description,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });
  final String label;
  final String description;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final foreground = primary ? Colors.white : KartColors.ink;
    final secondary = primary ? Colors.white : KartColors.muted;
    return Material(
      color: primary ? KartColors.primaryDark : KartColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: primary ? KartColors.primaryDark : KartColors.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          child: Row(
            children: [
              Icon(icon, color: foreground, size: 23),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -.35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        color: secondary,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded, size: 19, color: foreground),
            ],
          ),
        ),
      ),
    );
  }
}
