import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:flutter/material.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import 'authenticated_session_gate.dart';
import 'get_started_screen.dart';
import 'data/registration_identity.dart';
import 'data/registration_repository.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({
    super.key,
    this.supplier = false,
    this.authenticated = false,
    this.repository,
    this.identity,
    this.onApproved,
  });
  final bool supplier;
  final bool authenticated;
  final RegistrationRepository? repository;
  final RegistrationIdentity? identity;
  final VoidCallback? onApproved;
  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _organization = TextEditingController();
  final _code = TextEditingController();
  late final RegistrationRepository _repository;
  late String _role;
  bool _busy = false;
  bool _verified = false;
  bool _codeSent = false;
  bool _statusLoaded = true;
  String? _error;
  RegistrationAccount? _account;
  RegistrationIdentity get _identity =>
      widget.identity ??
      ClerkRegistrationIdentity(ClerkAuth.of(context, listen: false));
  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? RegistrationRepository();
    _role = widget.supplier ? 'supplier' : 'staff';
    _verified = widget.authenticated;
    _statusLoaded = !widget.authenticated;
    if (widget.authenticated) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _email,
      _password,
      _confirmation,
      _organization,
      _code,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is CampusApiException
              ? error.message
              : error is clerk.ClerkError
              ? error.errors?.errorMessage ?? error.message
              : error is StateError
              ? error.message.toString()
              : 'Unable to continue. Check your connection and details, then retry. If this email already has an account, sign in instead.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _approved() {
    if (widget.onApproved != null) {
      widget.onApproved!();
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AuthenticatedSessionGate()),
      (_) => false,
    );
  }

  Future<void> _refresh() => _run(() async {
    final account = await _repository.status(await _identity.token());
    if (!mounted) return;
    setState(() {
      _account = account;
      _statusLoaded = true;
    });
    if (account?.approved == true) _approved();
  });
  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    await _run(() async {
      if (!_verified && !_codeSent) {
        final verified = await _identity.start(
          name: _name.text,
          email: _email.text,
          password: _password.text,
        );
        if (!mounted) return;
        setState(() {
          _verified = verified;
          _codeSent = !verified;
        });
        _password.clear();
        _confirmation.clear();
        if (!verified) return;
      } else if (!_verified) {
        await _identity.verify(_code.text);
        if (!mounted) return;
        setState(() => _verified = true);
      }
      final account = await _repository.submit(
        await _identity.token(),
        role: _role,
        displayName: _name.text,
        organizationName: _role == 'supplier' ? _organization.text : null,
      );
      if (!mounted) return;
      setState(() => _account = account);
      if (account.approved) _approved();
    });
  }

  Future<void> _signOut() => _run(() async {
    await _identity.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const GetStartedScreen()),
      (_) => false,
    );
  });
  String? _nameValidator(String? value, int max) =>
      value == null || value.trim().length < 2 || value.trim().length > max
      ? 'Enter between 2 and $max characters.'
      : null;
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(
        title: Text(
          _account == null ? 'Register for CampusKart' : 'Access request',
        ),
        automaticallyImplyLeading: !widget.authenticated,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Access requires administrator approval. Email verification alone does not grant campus access.',
                ),
                const SizedBox(height: 20),
                if (!_statusLoaded) ...[
                  const Text('Checking your registration...'),
                  FilledButton(
                    onPressed: _busy ? null : _refresh,
                    child: const Text('Retry status check'),
                  ),
                ] else if (_account != null) ...[
                  Text(
                    _account!.status == 'pending'
                        ? 'Awaiting administrator approval'
                        : _account!.status == 'active'
                        ? 'Awaiting supplier organization approval'
                        : 'Access is ${_account!.status}',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _account!.role == 'supplier'
                        ? 'Your supplier organization and account must both be approved. Contact the CampusKart administrator.'
                        : 'The administrator will verify your staff eligibility and approve your request.',
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _refresh,
                    child: const Text('Check approval status'),
                  ),
                ] else ...[
                  if (!_codeSent)
                    DropdownButtonFormField<String>(
                      initialValue: _role,
                      decoration: const InputDecoration(
                        labelText: 'Register as',
                      ),
                      items: const [
                        DropdownMenuItem(value: 'staff', child: Text('Staff')),
                        DropdownMenuItem(
                          value: 'supplier',
                          child: Text('Supplier'),
                        ),
                      ],
                      onChanged: _busy
                          ? null
                          : (value) => setState(() => _role = value!),
                    ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _name,
                    enabled: !_busy && !_codeSent,
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: (value) => _nameValidator(value, 100),
                  ),
                  if (_role == 'supplier') ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _organization,
                      enabled: !_busy && !_codeSent,
                      decoration: const InputDecoration(
                        labelText: 'Supplier organization name',
                      ),
                      validator: (value) => _nameValidator(value, 150),
                    ),
                  ],
                  if (!_verified && !_codeSent) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _email,
                      enabled: !_busy,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (value) =>
                          value != null &&
                              RegExp(
                                r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                              ).hasMatch(value.trim())
                          ? null
                          : 'Enter a valid email.',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: true,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: const InputDecoration(labelText: 'Password'),
                      validator: (value) => value != null && value.length >= 8
                          ? null
                          : 'Use at least 8 characters.',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _confirmation,
                      enabled: !_busy,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirm password',
                      ),
                      validator: (value) => value == _password.text
                          ? null
                          : 'Passwords must match.',
                    ),
                  ],
                  if (_codeSent && !_verified) ...[
                    const SizedBox(height: 16),
                    Text('Enter the verification code sent to ${_email.text}.'),
                    TextFormField(
                      controller: _code,
                      enabled: !_busy,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      decoration: const InputDecoration(
                        labelText: 'Email verification code',
                      ),
                      validator: (value) =>
                          value != null &&
                              RegExp(r'^\d{6}$').hasMatch(value.trim())
                          ? null
                          : 'Enter the six-digit code.',
                    ),
                    TextButton(
                      onPressed: _busy ? null : () => _run(_identity.resend),
                      child: const Text('Resend code'),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(
                      _verified
                          ? 'Submit access request'
                          : _codeSent
                          ? 'Verify email and submit'
                          : 'Create account',
                    ),
                  ),
                ],
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Processing registration',
                      ),
                    ),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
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
                if (_verified || widget.authenticated)
                  TextButton(
                    onPressed: _busy ? null : _signOut,
                    child: const Text('Sign out'),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
