import 'dart:convert';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/admin/campus_audit_event.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/widgets/kart_ui.dart';
import 'data/admin_audit_repository.dart';
import '../auth/sign_in_screen.dart';

class AdminAuditLogScreen extends StatefulWidget {
  const AdminAuditLogScreen({super.key, this.repository, this.sessionToken});

  final AdminAuditRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<AdminAuditLogScreen> createState() => _AdminAuditLogScreenState();
}

class _AdminAuditLogScreenState extends State<AdminAuditLogScreen> {
  late final AdminAuditRepository _repository;
  bool _fetching = false;
  final _search = TextEditingController();
  List<CampusAuditEvent> _events = const [];
  String _source = 'all';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AdminAuditRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _load() async {
    if (!mounted || _fetching) return;
    final source = _source;
    final query = _search.text.trim();
    // Match the API's UTF-16 length check, including multi-unit characters.
    if (query.length > 80) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Search text is too long. Shorten it before searching.',
          ),
        ),
      );
      return;
    }
    _fetching = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final events = await _repository.search(
        await _token(),
        source: source,
        query: query,
      );
      if (!mounted) return;
      setState(() {
        _events = events;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is CampusApiException
            ? switch (error.statusCode) {
                401 =>
                  'Your session has expired. Sign in again to view audit records.',
                403 =>
                  'Audit log access is unavailable. Contact the CampusKart administrator.',
                _ =>
                  'Audit records are temporarily unavailable. Retry when the service is ready.',
              }
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart audit log failed: $error');
    } finally {
      _fetching = false;
    }
  }

  void _showDetail(CampusAuditEvent event) {
    final details = const JsonEncoder.withIndent(
      '  ',
    ).convert(event.changedFields ?? const <String, Object?>{});
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_actionLabel(event.action)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailLine('Actor', event.actor),
              _detailLine('Entity', '${event.entityType} · ${event.entityId}'),
              _detailLine('Recorded', _timestamp(event.createdAt)),
              if (event.reason?.isNotEmpty == true)
                _detailLine('Reason', event.reason!),
              const SizedBox(height: 12),
              const Text(
                'Recorded fields',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              SelectableText(
                details,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.canvas,
    appBar: AppBar(
      title: const Text('Audit log'),
      actions: [
        IconButton(
          tooltip: 'Refresh audit log',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading audit records',
              ),
            )
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(hasScrollBody: false, child: _errorState()),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                _intro(),
                const SizedBox(height: 16),
                _searchField(),
                const SizedBox(height: 12),
                _filters(),
                const SizedBox(height: 16),
                if (_events.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 52),
                    child: Center(
                      child: Text('No audit events match these filters.'),
                    ),
                  )
                else
                  ..._events.map(_eventCard),
              ],
            ),
    ),
  );

  Widget _intro() => const KartHeroCard(
    eyebrow: 'Audit trail',
    title: 'Operational history',
    subtitle:
        'Read-only records of access, catalog, order, payment and support actions.',
    icon: Icons.history_rounded,
  );

  Widget _searchField() => TextField(
    controller: _search,
    maxLength: 80,
    textInputAction: TextInputAction.search,
    onSubmitted: (_) => _load(),
    decoration: InputDecoration(
      labelText: 'Search actor, action, or entity',
      prefixIcon: const Icon(Icons.search_rounded),
      suffixIcon: IconButton(
        tooltip: 'Search audit records',
        onPressed: _loading ? null : _load,
        icon: const Icon(Icons.arrow_forward_rounded),
      ),
    ),
  );

  Widget _filters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children:
          const [
                ('all', 'All'),
                ('access', 'Access'),
                ('catalog', 'Catalog'),
                ('order', 'Orders'),
                ('payment', 'Payments'),
                ('support', 'Support'),
              ]
              .map(
                (filter) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(filter.$2),
                    selected: _source == filter.$1,
                    showCheckmark: false,
                    onSelected: _loading
                        ? null
                        : (_) {
                            setState(() => _source = filter.$1);
                            _load();
                          },
                    selectedColor: KartColors.ink,
                    backgroundColor: KartColors.canvas,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    labelStyle: TextStyle(
                      color: _source == filter.$1
                          ? Colors.white
                          : KartColors.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              )
              .toList(),
    ),
  );

  Widget _eventCard(CampusAuditEvent event) => KartCard(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    onTap: () => _showDetail(event),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: _sourceColor(event.source).withValues(alpha: .12),
            borderRadius: BorderRadius.circular(KartRadii.sm),
          ),
          child: Icon(
            _sourceIcon(event.source),
            size: 19,
            color: _sourceColor(event.source),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _actionLabel(event.action),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${event.actor} · ${_timestamp(event.createdAt)}',
                style: const TextStyle(fontSize: 12, color: KartColors.muted),
              ),
            ],
          ),
        ),
        const Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: KartColors.muted,
        ),
      ],
    ),
  );

  Widget _detailLine(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text.rich(
      TextSpan(
        style: DefaultTextStyle.of(context).style,
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          TextSpan(text: value),
        ],
      ),
    ),
  );

  Widget _errorState() {
    final isExpired = _error?.contains('session has expired') == true;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
              size: 42,
              color: KartColors.muted,
            ),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: isExpired
                  ? () async {
                      try {
                        await ClerkAuth.of(context, listen: false).signOut();
                        if (!mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const SignInScreen(),
                          ),
                          (route) => false,
                        );
                      } catch (error) {
                        debugPrint('CampusKart session cleanup failed: $error');
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Unable to sign out. Please try again.',
                              ),
                            ),
                          );
                        }
                      }
                    }
                  : _load,
              icon: Icon(
                isExpired ? Icons.login_rounded : Icons.refresh_rounded,
              ),
              label: Text(isExpired ? 'Sign in' : 'Retry'),
            ),
          ],
        ),
      ),
    );
  }

  IconData _sourceIcon(String source) => switch (source) {
    'catalog' => Icons.inventory_2_outlined,
    'order' => Icons.receipt_long_outlined,
    'support' => Icons.support_agent_rounded,
    'payment' => Icons.verified_outlined,
    _ => Icons.admin_panel_settings_outlined,
  };

  Color _sourceColor(String source) => switch (source) {
    'catalog' => const Color(0xFF17634A),
    'order' => const Color(0xFF9A6500),
    _ => KartColors.primary,
  };

  String _actionLabel(String action) {
    final words = action.split('_').where((word) => word.isNotEmpty);
    final label = words
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
    return label.isEmpty ? 'Audit event' : label;
  }

  String _timestamp(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year} · ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}
