import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';

class SessionExpiredScreen extends StatelessWidget {
  const SessionExpiredScreen({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    body: SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.lock_clock_outlined,
                    size: 64,
                    color: KartColors.primary,
                    semanticLabel: 'Session expired',
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Your session has expired',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: KartColors.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'For your security, sign in again to continue using CampusKart.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: KartColors.muted, height: 1.5),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: onContinue,
                      child: const Text('Return to sign in'),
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
