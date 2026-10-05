import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';

class SupplierAccessScreen extends StatelessWidget {
  const SupplierAccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Supplier workspace')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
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
                'Supplier onboarding and workspace sign-in will be connected after your organization has been approved by a CampusKart administrator.',
                style: TextStyle(
                  color: KartColors.muted,
                  height: 1.5,
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Back to role selection'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
