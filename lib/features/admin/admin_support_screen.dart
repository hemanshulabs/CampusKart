import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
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
        KartToast.error(context, 'Could not sign out. Please retry.');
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
    KartToast.success(context, '${updated.reference} resolved.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.canvas,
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
                const KartHeroCard(
                  eyebrow: 'Staff support',
                  title: 'Support queue',
                  subtitle:
                      'Review order issues raised by staff and record a clear resolution.',
                  icon: Icons.support_agent_rounded,
                ),
                const SizedBox(height: 12),
                if (_error != null)
                  KartStateView(
                    icon: _expired
                        ? Icons.lock_clock_outlined
                        : Icons.cloud_off_rounded,
                    tone: _expired ? KartTone.warning : KartTone.neutral,
                    message: _error!,
                    actionLabel: _expired ? 'Sign in' : 'Retry',
                    actionIcon: _expired
                        ? Icons.login_rounded
                        : Icons.refresh_rounded,
                    onAction: _expired ? _signIn : _load,
                  )
                else if (_requests.isEmpty)
                  const KartStateView(
                    icon: Icons.inbox_outlined,
                    title: 'No support requests yet.',
                    message:
                        'New order-linked issues submitted by staff will appear here.',
                  )
                else
                  for (final request in _requests)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTile(
                          key: ValueKey(request.reference),
                          shape: const Border(),
                          collapsedShape: const Border(),
                          title: Text(
                            request.reference,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Order #${request.orderReference}\n${request.status == "open" ? "Open" : "Resolved"}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: KartColors.muted,
                              ),
                            ),
                          ),
                          expandedCrossAxisAlignment: CrossAxisAlignment.start,
                          childrenPadding: const EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            16,
                          ),
                          children: [
                            KartStatusBadge(
                              label: request.issueType
                                  .replaceAll('_', ' ')
                                  .toUpperCase(),
                              tone: request.status == 'open'
                                  ? KartTone.warning
                                  : KartTone.success,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              request.message,
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 1.45,
                              ),
                            ),
                            if (request.resolution case final note?) ...[
                              const SizedBox(height: 12),
                              KartBanner(
                                tone: KartTone.success,
                                message: 'Resolution: $note',
                              ),
                            ],
                            if (request.status == 'open') ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 42,
                                child: FilledButton.icon(
                                  onPressed: () => _resolve(request),
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Resolve request'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
  );
}
