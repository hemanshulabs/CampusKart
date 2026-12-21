import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/config/runtime_config.dart';
import '../../core/widgets/kart_ui.dart';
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
        'Sign-in is not configured for this build. Contact the app administrator.',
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
          'This password has appeared in a known breach. Please choose a new password.',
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
        'Additional verification is required. Contact the CampusKart administrator.',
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
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SecondFactorDialog(
        title: _secondFactorTitle(factor.strategy),
        instructions: _secondFactorInstructions(factor.strategy),
        strategy: factor.strategy,
      ),
    );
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
              ? 'Unable to start your session. Please try again.'
              : 'Unable to start your session. Please try again.',
        );
      } catch (error) {
        lastError = error;
      }

      if (attempt < 4) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }

    throw StateError(
      'Unable to complete sign-in. Please try again. ($lastError)',
    );
  }

  String? _error;

  void _showMessage(String message) {
    if (!mounted) return;
    setState(() => _error = message);
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: KartColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (canPop)
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                )
              else
                const SizedBox(height: 16),
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  padding: const EdgeInsets.all(10),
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
              const SizedBox(height: 22),
              Text(
                widget.workspaceLabel == null
                    ? 'CampusKart sign in'
                    : '${widget.workspaceLabel} sign in',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: KartColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'Use your approved K. K. Wagh College account to open your workspace.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: KartColors.muted,
                  ),
                ),
              ),
              if (_error == null)
                const SizedBox(height: 30)
              else
                Padding(
                  padding: const EdgeInsets.only(top: 22, bottom: 16),
                  child: KartBanner(message: _error!, tone: KartTone.danger),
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
              const SizedBox(height: 14),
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
              const SizedBox(height: 22),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: _isLoading ? null : _handleSignIn,
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                            semanticsLabel: 'Authenticating your account',
                          ),
                        )
                      : const Text('Sign In', style: TextStyle(fontSize: 15)),
                ),
              ),
              const SizedBox(height: 20),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 15,
                    color: KartColors.muted,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Private access for approved staff',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: KartColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              if (widget.workspaceLabel != 'Administrator')
                Center(
                  child: TextButton(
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
                ),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pushNamed(AccessInformationScreen.routeName),
                  child: const Text('Need access or having trouble?'),
                ),
              ),
              const SizedBox(height: 20),
              const KartBanner(
                tone: KartTone.neutral,
                icon: Icons.verified_user_outlined,
                message:
                    'Protected sign-in for authorized K. K. Wagh College accounts.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Owns the verification-code controller through the dialog's closing animation
/// so the exiting TextField never rebuilds against a disposed controller.
class _SecondFactorDialog extends StatefulWidget {
  const _SecondFactorDialog({
    required this.title,
    required this.instructions,
    required this.strategy,
  });

  final String title;
  final String instructions;
  final clerk.Strategy strategy;

  @override
  State<_SecondFactorDialog> createState() => _SecondFactorDialogState();
}

class _SecondFactorDialogState extends State<_SecondFactorDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _controller.text.trim().toLowerCase();
    if (widget.strategy.mightAccept(code)) {
      Navigator.of(context).pop(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBackupCode = widget.strategy.requiresTextualCode;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(widget.instructions),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: isBackupCode
                ? TextInputType.text
                : TextInputType.number,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Verify')),
      ],
    );
  }
}
