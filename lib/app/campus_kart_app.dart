import 'dart:async';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../core/config/app_theme.dart';
import '../core/config/runtime_config.dart';
import '../features/auth/access_information_screen.dart';
import '../features/auth/get_started_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/auth/authenticated_session_gate.dart';

class CampusKartApp extends StatefulWidget {
  const CampusKartApp({super.key});

  @override
  State<CampusKartApp> createState() => _CampusKartAppState();
}

/// Kept as the entry widget name expected by Flutter's generated test shell.
class MyApp extends CampusKartApp {
  const MyApp({super.key});
}

class _CampusKartAppState extends State<CampusKartApp> {
  bool _showSplash = true;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    _splashTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _showSplash = false);
    });
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final materialApp = MaterialApp(
      title: 'CampusKart',
      debugShowCheckedModeBanner: false,
      theme: buildCampusKartTheme(),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: _showSplash
            ? const SplashScreen(key: ValueKey('splash'))
            : RuntimeConfig.clerkConfigured
            ? const ClerkAuthBuilder(
                signedInBuilder: _signedInBuilder,
                signedOutBuilder: _signedOutBuilder,
              )
            : const GetStartedScreen(key: ValueKey('get-started')),
      ),
      onGenerateRoute: (settings) {
        if (settings.name == AccessInformationScreen.routeName) {
          return MaterialPageRoute<void>(
            builder: (_) => const AccessInformationScreen(),
          );
        }
        return null;
      },
    );

    if (!RuntimeConfig.clerkConfigured) return materialApp;

    return ClerkAuth(
      config: ClerkAuthConfig(
        publishableKey: RuntimeConfig.clerkPublishableKey,
        // Keep the CampusKart splash visible while Clerk initializes instead
        // of replacing the whole app with the SDK's indefinite spinner.
        loading: materialApp,
        httpConnectionTimeout: const Duration(seconds: 5),
      ),
      child: materialApp,
    );
  }

  static Widget _signedInBuilder(BuildContext context, ClerkAuthState auth) =>
      const AuthenticatedSessionGate(key: ValueKey('session-gate'));

  static Widget _signedOutBuilder(BuildContext context, ClerkAuthState auth) =>
      const GetStartedScreen(key: ValueKey('get-started'));
}
