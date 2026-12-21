import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
import '../supplier/supplier_sign_in_screen.dart';
import 'registration_screen.dart';

class SupplierAccessScreen extends StatelessWidget {
  const SupplierAccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Supplier workspace')),
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: KartColors.primary.withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Icon(
                          Icons.local_shipping_outlined,
                          size: 34,
                          color: KartColors.primary,
                          semanticLabel: 'Supplier workspace',
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Register your supplier organization.',
                      style: TextStyle(
                        fontSize: 28,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.7,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Create your account and verify your email in the app. Your organization and named contact must then be approved by a CampusKart administrator before you can manage products or orders.',
                      style: TextStyle(
                        color: KartColors.muted,
                        height: 1.5,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const KartCard(
                      color: KartColors.canvas,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'What suppliers can do',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: KartColors.ink,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            '• Submit products and prices for review\n• Keep stock quantities up to date\n• Prepare and mark assigned pickup orders',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.55,
                              color: KartColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SupplierSignInScreen(),
                          ),
                        ),
                        child: const Text('Sign in with approved account'),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const RegistrationScreen(supplier: true),
                        ),
                      ),
                      child: const Text('Register as supplier'),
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
}
