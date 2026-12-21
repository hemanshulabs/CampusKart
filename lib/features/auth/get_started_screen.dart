import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
import 'admin_sign_in_screen.dart';
import 'registration_screen.dart';
import 'sign_in_screen.dart';
import 'supplier_access_screen.dart';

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
                  vertical: 28,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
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
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: KartColors.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 52),
                    const Text(
                      'Your campus shop,\nready when you are.',
                      style: TextStyle(
                        color: KartColors.ink,
                        fontSize: 33,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.0,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'A private shopping space for the K. K. Wagh College community.',
                      style: TextStyle(
                        color: KartColors.muted,
                        fontSize: 16,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(height: 32),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: () => _showWorkspaceSheet(context),
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Get started',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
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
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Choose how to sign in',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.35,
                ),
              ),
              const SizedBox(height: 8),
              const KartBanner(
                message:
                    'Your workspace opens automatically based on your approved account role.',
                tone: KartTone.neutral,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _navigateTo(context, const SignInScreen());
                },
                icon: const Icon(Icons.badge_rounded, size: 19),
                label: const Text('Continue to sign in'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _navigateTo(context, const SupplierAccessScreen());
                },
                icon: const Icon(Icons.storefront_rounded, size: 19),
                label: const Text('Continue as supplier'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _navigateTo(context, const AdminSignInScreen());
                },
                icon: const Icon(Icons.admin_panel_settings_outlined, size: 19),
                label: const Text('Continue as administrator'),
              ),
              const SizedBox(height: 6),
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
