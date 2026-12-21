import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';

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
            child: KartStateView(
              icon: Icons.lock_clock_outlined,
              tone: KartTone.warning,
              semanticLabel: 'Session expired',
              title: 'Your session has expired',
              message:
                  'For your security, sign in again to continue using CampusKart.',
              actionLabel: 'Return to sign in',
              actionIcon: Icons.login_rounded,
              onAction: onContinue,
            ),
          ),
        ],
      ),
    ),
  );
}
