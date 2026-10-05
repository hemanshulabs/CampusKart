import 'dart:convert';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/admin/campus_audit_event.dart';
import '../../core/config/app_theme.dart';
import 'data/admin_audit_repository.dart';

class AdminAuditLogScreen extends StatefulWidget {
  const AdminAuditLogScreen({super.key});

  @override
  State<AdminAuditLogScreen> createState() => _AdminAuditLogScreenState();
}

class _AdminAuditLogScreenState extends State<AdminAuditLogScreen> {
  final _repository = AdminAuditRepository();
  final _search = TextEditingController();
  List<CampusAuditEvent> _events = const [];
  String _source = 'all';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<String> _token() async =>
      (await ClerkAuth.of(context, listen: false).sessionToken()).jwt;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final events = await _repository.search(
        await _token(),
        source: _source,
        query: _search.text,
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
        _error = 'Unable to load audit records.';
      });
      debugPrint('CampusKart audit log failed: $error');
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
          ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading audit records'))
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: FilledButton.tonalIcon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(_error!),
                    ),
                  ),
                ),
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

  Widget _intro() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: KartColors.ink,
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Operational history',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Read-only records of access, catalog, order, and payment actions.',
          style: TextStyle(color: Colors.white70),
        ),
      ],
    ),
  );

  Widget _searchField() => TextField(
    controller: _search,
    textInputAction: TextInputAction.search,
    onSubmitted: (_) => _load(),
    decoration: InputDecoration(
      labelText: 'Search actor, action, or entity',
      prefixIcon: const Icon(Icons.search_rounded),
      suffixIcon: IconButton(
        tooltip: 'Search audit records',
        onPressed: _load,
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
              ]
              .map(
                (filter) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(filter.$2),
                    selected: _source == filter.$1,
                    showCheckmark: false,
                    onSelected: (_) {
                      setState(() => _source = filter.$1);
                      _load();
                    },
                  ),
                ),
              )
              .toList(),
    ),
  );

  Widget _eventCard(CampusAuditEvent event) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: CircleAvatar(
        backgroundColor: _sourceColor(event.source).withValues(alpha: .13),
        foregroundColor: _sourceColor(event.source),
        child: Icon(_sourceIcon(event.source)),
      ),
      title: Text(
        _actionLabel(event.action),
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text('${event.actor} · ${_timestamp(event.createdAt)}'),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => _showDetail(event),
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

  IconData _sourceIcon(String source) => switch (source) {
    'catalog' => Icons.inventory_2_outlined,
    'order' => Icons.receipt_long_outlined,
    _ => Icons.admin_panel_settings_outlined,
  };

  Color _sourceColor(String source) => switch (source) {
    'catalog' => const Color(0xFF17634A),
    'order' => const Color(0xFF9A6500),
    _ => KartColors.primary,
  };

  String _actionLabel(String action) => action
      .split('_')
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');

  String _timestamp(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year} · ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}
