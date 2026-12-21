import 'dart:async';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../core/config/app_theme.dart';
import '../core/config/runtime_config.dart';
import '../core/notifications/push_session_scope.dart';
import '../features/auth/access_information_screen.dart';
import '../features/auth/get_started_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/home/notifications_screen.dart';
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
  final _navigator = GlobalKey<NavigatorState>();
  bool _openingInbox = false;

  Future<void> _openInbox() async {
    final navigator = _navigator.currentState;
    if (navigator == null || _openingInbox) return;
    _openingInbox = true;
    try {
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
      );
    } finally {
      _openingInbox = false;
    }
  }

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
      navigatorKey: _navigator,
      title: 'CampusKart',
      debugShowCheckedModeBanner: false,
      theme: buildCampusKartTheme(),
      builder: (context, child) => PushSessionScope(
        openInbox: _openInbox,
        child: child ?? const SizedBox.shrink(),
      ),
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
        // A failed initial token poll prevents this SDK's loading tree from
        // resolving. Fetch on demand inside the recoverable session gate.
        sessionTokenPolling: false,
        // Clerk does not install its inherited auth data until initialization
        // completes. Its loading tree must never contain ClerkAuthBuilder.
        loading: MaterialApp(
          title: 'CampusKart',
          debugShowCheckedModeBanner: false,
          theme: buildCampusKartTheme(),
          home: const SplashScreen(),
        ),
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
