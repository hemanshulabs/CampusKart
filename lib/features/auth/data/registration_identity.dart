import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:clerk_flutter/clerk_flutter.dart';

abstract class RegistrationIdentity {
  Future<bool> start({
    required String name,
    required String email,
    required String password,
  });
  Future<void> verify(String code);
  Future<void> resend();
  Future<String> token();
  Future<void> signOut();
}

/// Only public Clerk authentication calls run on the device. No secrets or role claims.
class ClerkRegistrationIdentity implements RegistrationIdentity {
  ClerkRegistrationIdentity(this.auth);
  final ClerkAuthState auth;
  @override
  Future<bool> start({
    required String name,
    required String email,
    required String password,
  }) async {
    await auth.resetClient();
    final names = name.trim().split(RegExp(r'\s+'));
    await auth.attemptSignUp(
      strategy: clerk.Strategy.emailCode,
      firstName: names.first,
      lastName: names.length > 1 ? names.skip(1).join(' ') : null,
      emailAddress: email.trim(),
      password: password,
      passwordConfirmation: password,
    );
    if (auth.session != null) return true;
    final missing = auth.signUp?.missingFields;
    if (missing != null && missing.isNotEmpty) {
      throw StateError(
        'Clerk requires additional fields. Configure email/password registration with email-code verification.',
      );
    }
    return false;
  }

  @override
  Future<void> verify(String code) async {
    await auth.attemptSignUp(
      strategy: clerk.Strategy.emailCode,
      code: code.trim(),
    );
    if (auth.session == null) {
      throw StateError(
        'Email verification is incomplete. Check the code and try again.',
      );
    }
  }

  @override
  Future<void> resend() async {
    await auth.resendCode(clerk.Strategy.emailCode);
  }

  @override
  Future<String> token() async => (await auth.sessionToken()).jwt;
  @override
  Future<void> signOut() => auth.signOut();
}
