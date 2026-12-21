import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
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
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const KartBanner(
                  tone: KartTone.neutral,
                  message:
                      'Access requires administrator approval. Email verification alone does not grant campus access.',
                ),
                const SizedBox(height: 20),
                if (!_statusLoaded) ...[
                  const KartCard(
                    color: KartColors.canvas,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Checking your registration...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _refresh,
                    child: const Text('Retry status check'),
                  ),
                ] else if (_account != null) ...[
                  _buildStatusCard(_account!),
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
                        prefixIcon: Icon(Icons.badge_outlined),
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
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (value) => _nameValidator(value, 100),
                  ),
                  if (_role == 'supplier') ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _organization,
                      enabled: !_busy && !_codeSent,
                      decoration: const InputDecoration(
                        labelText: 'Supplier organization name',
                        prefixIcon: Icon(Icons.storefront_outlined),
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
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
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
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        prefixIcon: Icon(Icons.lock_outline_rounded),
                      ),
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
                        prefixIcon: Icon(Icons.lock_outline_rounded),
                      ),
                      validator: (value) => value == _password.text
                          ? null
                          : 'Passwords must match.',
                    ),
                  ],
                  if (_codeSent && !_verified) ...[
                    const SizedBox(height: 16),
                    KartBanner(
                      tone: KartTone.info,
                      icon: Icons.mark_email_read_outlined,
                      message:
                          'Enter the verification code sent to ${_email.text}.',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _code,
                      enabled: !_busy,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      decoration: const InputDecoration(
                        labelText: 'Email verification code',
                        prefixIcon: Icon(Icons.pin_outlined),
                      ),
                      validator: (value) =>
                          value != null &&
                              RegExp(r'^\d{6}$').hasMatch(value.trim())
                          ? null
                          : 'Enter the six-digit code.',
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _busy ? null : () => _run(_identity.resend),
                        child: const Text('Resend code'),
                      ),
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
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  KartBanner(message: _error!, tone: KartTone.danger),
                ],
                if (_verified || widget.authenticated) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy ? null : _signOut,
                    child: const Text('Sign out'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildStatusCard(RegistrationAccount account) {
    final isPending = account.status == 'pending' || account.status == 'active';
    final headline = account.status == 'pending'
        ? 'Awaiting administrator approval'
        : account.status == 'active'
        ? 'Awaiting supplier organization approval'
        : 'Access is ${account.status}';
    return KartCard(
      color: KartColors.canvas,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KartStatusBadge(
            label: isPending ? 'Pending review' : 'Restricted',
            tone: isPending ? KartTone.warning : KartTone.danger,
            icon: isPending ? Icons.schedule_rounded : Icons.block_outlined,
          ),
          const SizedBox(height: 14),
          Text(
            headline,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            account.role == 'supplier'
                ? 'Your supplier organization and account must both be approved. Contact the CampusKart administrator.'
                : 'The administrator will verify your staff eligibility and approve your request.',
            style: const TextStyle(
              color: KartColors.muted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
