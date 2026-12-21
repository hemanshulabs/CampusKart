import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/auth/campus_account.dart';
import '../../core/auth/clerk_context.dart';
import '../../core/config/app_theme.dart';
import '../../core/notifications/push_notifications.dart';
import '../home/home_screen.dart';
import '../admin/admin_order_oversight_screen.dart';
import '../supplier/supplier_dashboard_screen.dart';
import 'data/campus_account_repository.dart';
import 'session_expired_screen.dart';
import 'registration_screen.dart';

class AuthenticatedSessionGate extends StatefulWidget {
  const AuthenticatedSessionGate({super.key});

  @override
  State<AuthenticatedSessionGate> createState() =>
      _AuthenticatedSessionGateState();
}

class _AuthenticatedSessionGateState extends State<AuthenticatedSessionGate> {
  final CampusAccountRepository _repository = CampusAccountRepository();
  bool _loading = true;
  String? _error;
  bool _sessionExpired = false;
  CampusAccount? _account;
  bool _registrationRequired = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreSession());
  }

  Future<void> _restoreSession() async {
    try {
      final auth = clerkAuthOrNull(context);
      if (auth == null) {
        throw StateError('Authentication is not ready. Please retry.');
      }
      final token = (await auth.sessionToken()).jwt;
      final account = await _repository.current(token);
      if (!mounted) return;
      if (auth.user?.id != account.clerkUserId || account.status != 'active') {
        throw const CampusApiException(
          'Session changed. Sign in again.',
          statusCode: 401,
        );
      }
      if (account.role == CampusRole.staff) {
        // Push is optional and must not block access to the shopping workspace.
        PushNotifications.instance
            .attach(account.clerkUserId, () async {
              if (auth.user?.id != account.clerkUserId) {
                throw StateError('Staff session changed.');
              }
              final token = await auth.sessionToken();
              if (auth.user?.id != account.clerkUserId) {
                throw StateError('Staff session changed.');
              }
              return token.jwt;
            })
            .catchError((Object _) {
              debugPrint('Optional push registration unavailable.');
            });
      } else {
        PushNotifications.instance.stop();
      }
      if (mounted) {
        setState(() {
          _loading = false;
          _error = null;
          _account = account;
        });
      }
    } on CampusApiException catch (error) {
      if (mounted && (error.statusCode == 401 || error.statusCode == 403)) {
        PushNotifications.instance.stop();
      }
      if (error.statusCode == 401) {
        if (mounted) {
          setState(() {
            _loading = false;
            _sessionExpired = true;
          });
        }
        return;
      }
      if (error.statusCode == 403) {
        if (mounted) {
          setState(() {
            _loading = false;
            _registrationRequired = true;
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.message;
        });
      }
    } catch (error) {
      debugPrint('CampusKart session restore failed: $error');
      if (mounted) {
        setState(() {
          _loading = false;
          _error =
              'Unable to restore your session. Check your connection and retry.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            semanticsLabel: 'Restoring active session',
          ),
        ),
      );
    }
    if (_sessionExpired) {
      return SessionExpiredScreen(
        onContinue: () async {
          await ClerkAuth.of(context, listen: false).signOut();
        },
      );
    }
    if (_registrationRequired) {
      return RegistrationScreen(
        authenticated: true,
        onApproved: () {
          setState(() {
            _registrationRequired = false;
            _loading = true;
          });
          _restoreSession();
        },
      );
    }
    if (_error != null) {
      return Scaffold(
        backgroundColor: KartColors.surface,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 56,
                  color: KartColors.muted,
                ),
                const SizedBox(height: 16),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: KartColors.muted),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _loading = true;
                      _error = null;
                    });
                    _restoreSession();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return campusWorkspaceForRole(_account!.role);
  }
}

/// Selects the workspace only after the server has returned the approved role.
/// The app never accepts a role chosen by the user.
Widget campusWorkspaceForRole(CampusRole role) => switch (role) {
  CampusRole.staff => const HomeScreen(),
  CampusRole.supplier => const SupplierDashboardScreen(),
  CampusRole.administrator => const AdminOrderOversightScreen(),
};
