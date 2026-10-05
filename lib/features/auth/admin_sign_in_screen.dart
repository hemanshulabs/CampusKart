import 'package:flutter/material.dart';

import 'sign_in_screen.dart';

/// Administrator entry reuses Clerk sign-in and the server-owned role gate.
class AdminSignInScreen extends StatelessWidget {
  const AdminSignInScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const SignInScreen(workspaceLabel: 'Administrator');
}
