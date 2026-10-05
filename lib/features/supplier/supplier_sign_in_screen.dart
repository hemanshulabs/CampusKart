import 'package:flutter/material.dart';

import '../auth/sign_in_screen.dart';

/// Supplier entry reuses Clerk sign-in and the server-owned role gate.
class SupplierSignInScreen extends StatelessWidget {
  const SupplierSignInScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const SignInScreen(workspaceLabel: 'Supplier');
}
