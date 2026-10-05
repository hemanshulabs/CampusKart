import 'package:flutter/material.dart';
import '../../core/config/app_theme.dart';

class AccessRestrictedScreen extends StatelessWidget {
  final bool isNetworkIssue;

  const AccessRestrictedScreen({super.key, this.isNetworkIssue = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: KartColors.ink),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 80,
                width: 80,
                decoration: BoxDecoration(
                  color: KartColors.canvas,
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
                    size: 40,
                    color: KartColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Text(
                isNetworkIssue
                    ? 'Campus Network Required'
                    : 'Access Restricted',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: KartColors.ink,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isNetworkIssue
                    ? 'CampusKart can only be accessed while connected to the K. K. Wagh College network or through the approved VPN.'
                    : 'Your account has not been authorized for access to the private staff shop. If you believe this is a mistake, please contact the administration.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.5,
                  color: KartColors.muted,
                ),
              ),
              const Spacer(),
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: KartColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  child: const Text(
                    'Return to Sign In',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (!isNetworkIssue)
                Center(
                  child: TextButton(
                    onPressed: () {},
                    child: const Text(
                      'Request Access',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: KartColors.ink,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
