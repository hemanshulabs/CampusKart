import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../supplier/supplier_sign_in_screen.dart';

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
                      'Supplier access is invitation-only.',
                      style: TextStyle(
                        fontSize: 28,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.7,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Your organization and named contact must be approved by a CampusKart administrator. If you already have an approved account, sign in below. New supplier invitations are not available in the app yet.',
                      style: TextStyle(
                        color: KartColors.muted,
                        height: 1.5,
                        fontSize: 14,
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
