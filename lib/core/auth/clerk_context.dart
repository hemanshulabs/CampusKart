import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/widgets.dart';

/// Reads Clerk only when the screen is mounted inside the app's ClerkAuth
/// provider. This keeps preview/widget shells from throwing an assertion while
/// the real app still uses the normal Clerk session state.
ClerkAuthState? clerkAuthOrNull(BuildContext context, {bool listen = false}) {
  if (context.findAncestorWidgetOfExactType<ClerkAuth>() == null) return null;
  try {
    return ClerkAuth.of(context, listen: listen);
  } on AssertionError {
    // A ClerkAuth ancestor can exist while its loading tree is displayed,
    // before the SDK has installed the inherited data used by `of`.
    return null;
  } on TypeError {
    // The SDK's null assertion is a TypeError in release builds.
    return null;
  }
}
