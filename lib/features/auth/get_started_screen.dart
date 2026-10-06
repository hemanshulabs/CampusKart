import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import 'admin_sign_in_screen.dart';
import 'sign_in_screen.dart';
import 'supplier_access_screen.dart';
import 'registration_screen.dart';

class GetStartedScreen extends StatelessWidget {
  const GetStartedScreen({super.key});

  void _navigateTo(BuildContext context, Widget destination) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => destination));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.surface,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: KartColors.primary,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Image.asset(
                            'assets/images/White Shopping Cart Icon.png',
                            fit: BoxFit.contain,
                            semanticLabel: 'CampusKart shopping cart logo',
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'CampusKart',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: KartColors.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 48),
                    const Text(
                      'Your campus shop,\nready when you are.',
                      style: TextStyle(
                        color: KartColors.ink,
                        fontSize: 32,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'A private shopping space for the K. K. Wagh College community.',
                      style: TextStyle(
                        color: KartColors.muted,
                        fontSize: 16,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: () => _showWorkspaceSheet(context),
                        child: const Text(
                          'Get started',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Private access • Staff and approved suppliers',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: KartColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showWorkspaceSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Choose how to sign in',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KartColors.canvas,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 20,
                      color: KartColors.muted,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'This choice does not grant access. Your approved server role decides your workspace.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: KartColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _navigateTo(context, const SignInScreen());
                },
                icon: const Icon(Icons.badge_rounded),
                label: const Text('Continue to sign in'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _navigateTo(context, const SupplierAccessScreen());
                },
                icon: const Icon(Icons.storefront_rounded),
                label: const Text('Continue as supplier'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _navigateTo(context, const AdminSignInScreen());
                },
                icon: const Icon(Icons.admin_panel_settings_outlined),
                label: const Text('Continue as administrator'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _navigateTo(context, const RegistrationScreen());
                },
                child: const Text('Register as staff or supplier'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
