import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
import 'access_information_screen.dart';

class AccessRestrictedScreen extends StatelessWidget {
  final bool isNetworkIssue;

  const AccessRestrictedScreen({super.key, this.isNetworkIssue = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: Container(
                  height: 76,
                  width: 76,
                  decoration: const BoxDecoration(
                    color: KartColors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: Semantics(
                    label: isNetworkIssue
                        ? 'Campus network unavailable'
                        : 'Access blocked',
                    child: Icon(
                      isNetworkIssue
                          ? Icons.wifi_off_rounded
                          : Icons.block_rounded,
                      size: 36,
                      color: KartColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                isNetworkIssue
                    ? 'Campus Network Required'
                    : 'Access Restricted',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: KartColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isNetworkIssue
                    ? 'CampusKart can only be accessed while connected to the K. K. Wagh College network or through the approved VPN.'
                    : 'Your account has not been authorized for access to the private staff shop. If you believe this is a mistake, contact the campus administrator.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: KartColors.muted,
                ),
              ),
              const SizedBox(height: 24),
              KartBanner(
                tone: KartTone.neutral,
                message: isNetworkIssue
                    ? 'Switch to campus Wi-Fi or your approved VPN, then return and try again.'
                    : 'Approved accounts open automatically once verified by an administrator.',
              ),
              const Spacer(),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Return to Sign In'),
                ),
              ),
              if (!isNetworkIssue) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pushNamed(AccessInformationScreen.routeName),
                  child: const Text('View access help'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
