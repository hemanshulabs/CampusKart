import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/config/runtime_config.dart';
import 'access_information_screen.dart';
import 'authenticated_session_gate.dart';
import 'data/demo_sign_in.dart';
import 'registration_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, this.workspaceLabel});

  /// Entry-point context only. Authorization always comes from `/me`.
  final String? workspaceLabel;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (_isLoading) return;
    final email = signInIdentifier(_emailController.text);
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      _showMessage('Enter your college email and password.');
      return;
    }

    if (!RuntimeConfig.clerkConfigured) {
      _showMessage(
        'Authentication is not configured for this build. Use a Clerk publishable key.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });
    final auth = ClerkAuth.of(context);
    try {
      // A previous interrupted attempt can remain persisted by the beta SDK.
      // Start this attempt from a clean Clerk client state.
      await auth.resetClient();
      await auth.attemptSignIn(
        strategy: clerk.Strategy.password,
        identifier: email,
        password: password,
      );
      if (!await _completeSecondFactorIfRequired(auth)) return;

      await _readSessionToken(auth);
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const AuthenticatedSessionGate(),
        ),
      );
    } on CampusApiException catch (error) {
      _showMessage(error.message);
    } on clerk.ClerkError catch (error) {
      final message = error.toString().toLowerCase();
      if (message.contains('breach')) {
        _showMessage(
          'Clerk blocked this exposed password. Use a new password.',
        );
      } else if (message.contains('code')) {
        _showMessage('Check the latest verification code and try again.');
      } else {
        _showMessage('Check your email and password and try again.');
      }
    } catch (_) {
      _showMessage('Unable to sign in. Check your details and try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<bool> _completeSecondFactorIfRequired(ClerkAuthState auth) async {
    final signIn = auth.signIn;
    if (signIn == null ||
        (!signIn.needsSecondFactor && !signIn.needsClientTrust)) {
      return true;
    }

    final codeFactors = signIn.supportedSecondFactors
        .where(
          (factor) =>
              factor.strategy.requiresNumericalCode ||
              factor.strategy.requiresTextualCode,
        )
        .toList();
    if (codeFactors.isEmpty) {
      throw StateError(
        'Clerk requires a second factor that this screen cannot complete.',
      );
    }

    final factor = codeFactors.firstWhere(
      (candidate) => candidate.strategy == clerk.Strategy.emailCode,
      orElse: () => codeFactors.first,
    );
    await auth.attemptSignIn(strategy: factor.strategy);

    if (!mounted) return false;
    final code = await _requestSecondFactorCode(factor);
    if (code == null) return false;

    await auth.attemptSignIn(strategy: factor.strategy, code: code);
    return true;
  }

  Future<String?> _requestSecondFactorCode(clerk.Factor factor) {
    final controller = TextEditingController();
    final isBackupCode = factor.strategy.requiresTextualCode;
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(_secondFactorTitle(factor.strategy)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(_secondFactorInstructions(factor.strategy)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: isBackupCode
                  ? TextInputType.text
                  : TextInputType.number,
              textInputAction: TextInputAction.done,
              maxLength: isBackupCode
                  ? clerk.Strategy.textualCodeLength
                  : clerk.Strategy.numericalCodeLength,
              decoration: InputDecoration(
                labelText: isBackupCode ? 'Backup code' : 'Verification code',
                hintText: isBackupCode ? '8-character code' : '6-digit code',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final code = controller.text.trim().toLowerCase();
              if (factor.strategy.mightAccept(code)) {
                Navigator.of(dialogContext).pop(code);
              }
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  String _secondFactorTitle(clerk.Strategy strategy) {
    if (strategy == clerk.Strategy.emailCode) return 'Check your email';
    if (strategy == clerk.Strategy.phoneCode) return 'Check your phone';
    if (strategy == clerk.Strategy.totp) return 'Open your authenticator';
    if (strategy == clerk.Strategy.backupCode) return 'Use a backup code';
    return 'Verify your sign-in';
  }

  String _secondFactorInstructions(clerk.Strategy strategy) {
    if (strategy == clerk.Strategy.emailCode) {
      return 'Enter the code sent to your verified email address. Check spam or junk mail.';
    }
    if (strategy == clerk.Strategy.phoneCode) {
      return 'Enter the code sent by SMS to your verified phone number.';
    }
    if (strategy == clerk.Strategy.totp) {
      return 'Enter the current six-digit code from your authenticator app. No email is sent for this method.';
    }
    if (strategy == clerk.Strategy.backupCode) {
      return 'Enter one of the backup codes saved when MFA was enabled.';
    }
    return 'Enter the verification code for this sign-in.';
  }

  Future<String> _readSessionToken(ClerkAuthState auth) async {
    Object? lastError;
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        if (auth.session != null) {
          return (await auth.sessionToken()).jwt;
        }
        final signIn = auth.signIn;
        final status = signIn?.status;
        lastError = StateError(
          status == null
              ? 'Clerk did not create an active session.'
              : 'Clerk did not create an active session (status: $status).',
        );
      } catch (error) {
        lastError = error;
      }

      if (attempt < 4) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }

    throw StateError(
      'Clerk sign-in completed without a usable session token: $lastError',
    );
  }

  String? _error;

  void _showMessage(String message) {
    if (!mounted) return;
    setState(() => _error = message);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: KartColors.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Image.asset(
                    'assets/images/White Shopping Cart Icon.png',
                    fit: BoxFit.contain,
                    semanticLabel: 'CampusKart shopping cart logo',
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                widget.workspaceLabel == null
                    ? 'CampusKart sign in'
                    : '${widget.workspaceLabel} sign in',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: KartColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Use your approved K. K. Wagh College account. Your server-approved role opens the correct workspace.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: KartColors.muted,
                  ),
                ),
              ),
              if (_error == null)
                const SizedBox(height: 32)
              else
                Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: KartColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: KartColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: KartColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                            semanticsLabel: _error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'College email',
                  hintText: 'name@kkwagh.edu.in',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _handleSignIn(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  hintText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Show password'
                        : 'Hide password',
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off
                          : Icons.visibility,
                      color: KartColors.muted,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _isLoading ? null : _handleSignIn,
                  child: _isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                            semanticsLabel: 'Authenticating your account',
                          ),
                        )
                      : const Text('Sign In'),
                ),
              ),
              const SizedBox(height: 24),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: KartColors.muted,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Private access for approved staff',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: KartColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              if (widget.workspaceLabel != 'Administrator')
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RegistrationScreen(
                              supplier: widget.workspaceLabel == 'Supplier',
                            ),
                          ),
                        ),
                  child: const Text('New staff or supplier? Register'),
                ),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pushNamed(AccessInformationScreen.routeName),
                  child: const Text('Need access or having trouble?'),
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KartColors.canvas,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 20,
                      color: KartColors.muted,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Sign-in is verified by Clerk, then access is checked by the CampusKart server.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: KartColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
