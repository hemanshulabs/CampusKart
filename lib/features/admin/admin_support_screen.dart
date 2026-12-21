import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../auth/admin_sign_in_screen.dart';
import '../orders/domain/campus_support_request.dart';
import 'data/admin_support_repository.dart';
import 'widgets/admin_audited_action_dialog.dart';

class AdminSupportScreen extends StatefulWidget {
  const AdminSupportScreen({super.key, this.repository, this.sessionToken});
  final AdminSupportRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<AdminSupportScreen> createState() => _AdminSupportScreenState();
}

class _AdminSupportScreenState extends State<AdminSupportScreen> {
  late final _repository = widget.repository ?? AdminSupportRepository();
  List<CampusSupportRequest> _requests = const [];
  bool _loading = false;
  bool _expired = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<String> _token() async {
    if (widget.sessionToken != null) return widget.sessionToken!();
    return (await ClerkAuth.of(context, listen: false).sessionToken()).jwt;
  }

  Future<void> _load() async {
    if (!mounted || _loading) return;
    setState(() {
      _loading = true;
      _expired = false;
      _error = null;
    });
    try {
      final requests = await _repository.list(await _token());
      if (mounted) setState(() => _requests = requests);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _requests = const [];
        _expired = error is CampusApiException && error.statusCode == 401;
        _error = adminLoadFailureMessage(error, 'Support');
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signIn() async {
    try {
      await ClerkAuth.of(context, listen: false).signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AdminSignInScreen()),
        (_) => false,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not sign out. Please retry.')),
        );
      }
    }
  }

  Future<void> _resolve(CampusSupportRequest request) async {
    final updated = await showDialog<CampusSupportRequest>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AdminAuditedActionDialog<CampusSupportRequest>(
        title: 'Resolve ${request.reference}',
        actionLabel: 'Mark resolved',
        isResolution: true,
        submit: (_, resolution) async =>
            _repository.resolve(await _token(), request.reference, resolution),
      ),
    );
    if (!mounted || updated == null) return;
    setState(
      () => _requests = [
        for (final item in _requests)
          if (item.reference != request.reference) item,
        updated,
      ],
    );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${updated.reference} resolved.')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Support requests'),
      actions: [
        IconButton(
          tooltip: 'Refresh requests',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Loading support requests',
            ),
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null) ...[
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  Center(
                    child: FilledButton.tonal(
                      onPressed: _expired ? _signIn : _load,
                      child: Text(_expired ? 'Sign in' : 'Retry'),
                    ),
                  ),
                ] else if (_requests.isEmpty)
                  const Center(child: Text('No support requests yet.'))
                else
                  for (final request in _requests)
                    Card(
                      color: KartColors.canvas,
                      child: ExpansionTile(
                        key: ValueKey(request.reference),
                        title: Text(
                          request.reference,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Order #${request.orderReference}\n${request.status == "open" ? "Open" : "Resolved"}',
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          16,
                        ),
                        children: [
                          Text(
                            request.issueType
                                .replaceAll('_', ' ')
                                .toUpperCase(),
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(request.message),
                          const SizedBox(height: 12),
                          if (request.resolution case final note?)
                            Text('Resolution: $note'),
                          if (request.status == 'open')
                            FilledButton.icon(
                              onPressed: () => _resolve(request),
                              icon: const Icon(Icons.check_rounded),
                              label: const Text('Resolve request'),
                            ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
  );
}
