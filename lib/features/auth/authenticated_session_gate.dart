import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/auth/campus_account.dart';
import '../../core/config/app_theme.dart';
import '../home/home_screen.dart';
import '../admin/admin_order_oversight_screen.dart';
import '../supplier/supplier_dashboard_screen.dart';

class AuthenticatedSessionGate extends StatefulWidget {
  const AuthenticatedSessionGate({super.key});

  @override
  State<AuthenticatedSessionGate> createState() =>
      _AuthenticatedSessionGateState();
}

class _AuthenticatedSessionGateState extends State<AuthenticatedSessionGate> {
  final CampusApiClient _apiClient = CampusApiClient();
  bool _loading = true;
  String? _error;
  CampusAccount? _account;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreSession());
  }

  Future<void> _restoreSession() async {
    final auth = ClerkAuth.of(context, listen: false);
    try {
      final token = (await auth.sessionToken()).jwt;
      final account = await _apiClient.getCurrentAccount(token);
      if (mounted) {
        setState(() {
          _loading = false;
          _error = null;
          _account = account;
        });
      }
    } on CampusApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await auth.signOut();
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
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
