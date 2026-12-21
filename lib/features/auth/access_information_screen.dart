import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';

class AccessInformationScreen extends StatelessWidget {
  const AccessInformationScreen({super.key});

  static const routeName = '/access-information';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Access help')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          children: [
            Container(
              height: 76,
              width: 76,
              decoration: BoxDecoration(
                color: KartColors.canvas,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.lock_person_outlined,
                size: 35,
                color: KartColors.primary,
              ),
            ),
            const SizedBox(height: 21),
            const Text(
              'CampusKart is for\napproved college staff.',
              style: TextStyle(
                fontSize: 27,
                height: 1.15,
                fontWeight: FontWeight.w800,
                letterSpacing: -.7,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Access is managed by the college so the campus shop stays private and available to its community.',
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: KartColors.muted,
              ),
            ),
            const SizedBox(height: 25),
            const _AccessStep(
              number: '01',
              icon: Icons.verified_user_outlined,
              title: 'Your account must be approved',
              body:
                  'Register in the app and verify your email. A CampusKart administrator must verify your staff eligibility and approve your request before shopping access is granted.',
            ),
            const SizedBox(height: 12),
            const _AccessStep(
              number: '02',
              icon: Icons.wifi_rounded,
              title: 'Connect to the college network',
              body:
                  'The app is intended for campus access. Use staff Wi-Fi or the college-approved VPN when one is available.',
            ),
            const SizedBox(height: 12),
            const KartBanner(
              message:
                  'Access is verified automatically when you sign in. This screen is for guidance only.',
              tone: KartTone.neutral,
            ),
            const SizedBox(height: 26),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Back to sign in'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccessStep extends StatelessWidget {
  const _AccessStep({
    required this.number,
    required this.icon,
    required this.title,
    required this.body,
  });

  final String number;
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => KartCard(
    padding: const EdgeInsets.all(16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 44,
          width: 44,
          decoration: BoxDecoration(
            color: KartColors.primarySoft,
            borderRadius: BorderRadius.circular(KartRadii.md),
          ),
          child: Icon(icon, size: 21, color: KartColors.primary),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'STEP $number',
                style: const TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 0.9,
                  color: KartColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: KartColors.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
