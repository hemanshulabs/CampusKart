import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/orders/campus_order.dart';
import '../auth/sign_in_screen.dart';
import 'data/order_support_repository.dart';
import 'domain/campus_support_request.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({
    super.key,
    this.initialOrder,
    this.repository,
    this.sessionToken,
  });

  final CampusOrder? initialOrder;
  final OrderSupportRepository? repository;
  final Future<String> Function()? sessionToken;

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  late final OrderSupportRepository _repository;
  final _messageController = TextEditingController();
  List<CampusOrder> _orders = const [];
  List<CampusSupportRequest> _requests = const [];
  String? _selectedOrderId;
  String _selectedIssue = 'missing_item';
  String? _error;
  bool _loading = true;
  bool _fetching = false;
  bool _submitting = false;

  static const _issueLabels = <String, String>{
    'missing_item': 'Missing Item',
    'wrong_item': 'Wrong Item',
    'quality_issue': 'Quality Issue',
    'other': 'Other',
  };

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? OrderSupportRepository();
    _selectedOrderId = widget.initialOrder?.id;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _load() async {
    if (!mounted || _submitting || _fetching) return;
    _fetching = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await _token();
      final snapshot = await _repository.load(token);
      if (!mounted) return;
      setState(() {
        _orders = snapshot.orders;
        _requests = snapshot.requests;
        if (!snapshot.orders.any((order) => order.id == _selectedOrderId)) {
          _selectedOrderId = snapshot.orders.isEmpty
              ? null
              : snapshot.orders.first.id;
        }
      });
    } on CampusApiException catch (error) {
      if (mounted) {
        setState(() {
          if (error.statusCode == 401 || error.statusCode == 403) {
            _requests = const [];
            _orders = const [];
            _selectedOrderId = null;
          }
          _error = error.statusCode == 403
              ? 'Staff access is required to view support requests.'
              : error.statusCode == 401
              ? 'Your session has expired. Sign in again to view your support requests.'
              : 'Support is temporarily unavailable. Retry when the service is ready.';
        });
      }
    } catch (error) {
      debugPrint('CampusKart support load failed: $error');
      if (mounted) {
        setState(
          () => _error =
              'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
        );
      }
    } finally {
      _fetching = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleSubmit() async {
    if (_submitting || _loading || _error != null) return;
    final orderId = _selectedOrderId;
    final message = _messageController.text.trim();
    if (orderId == null) {
      _showMessage('Choose an order before submitting a request.');
      return;
    }
    if (message.length < 10 || message.length > 1000) {
      _showMessage('Enter a message of 10 to 1000 characters.');
      return;
    }
    setState(() => _submitting = true);
    try {
      final request = await _repository.submit(
        await _token(),
        orderId: orderId,
        issueType: _selectedIssue,
        message: message,
      );
      if (!mounted) return;
      setState(() {
        _requests = [request, ..._requests];
        _messageController.clear();
        _submitting = false;
      });
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Request Submitted'),
          content: Text(
            'Your support reference is ${request.reference}. Keep it when contacting the college support team.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } on CampusApiException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      debugPrint('CampusKart support submission failed: $error');
      _showMessage('Unable to submit your request. Please try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final selectedOrder = _orders.where(
      (order) => order.id == _selectedOrderId,
    );
    final order = selectedOrder.isEmpty
        ? widget.initialOrder
        : selectedOrder.first;
    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(
        title: const Text(
          'Help & Support',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh support',
            onPressed: _loading || _submitting ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading && _orders.isEmpty
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading support orders and requests',
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F3EF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.support_agent_rounded,
                          color: Color(0xFF17634A),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Requests are saved for college support review. Support hours and response times will be published after approval.',
                            style: TextStyle(
                              color: Color(0xFF17634A),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_loading)
                    const LinearProgressIndicator(
                      semanticsLabel: "Refreshing support",
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: KartColors.canvas,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _error!.contains('session has expired')
                                ? Icons.lock_clock_outlined
                                : Icons.cloud_off_rounded,
                            size: 42,
                            color: KartColors.muted,
                            semanticLabel:
                                _error!.contains('session has expired')
                                ? 'Session expired'
                                : 'Support unavailable',
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: KartColors.muted,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton.tonalIcon(
                            onPressed: _error!.contains('session has expired')
                                ? () async {
                                    await ClerkAuth.of(
                                      context,
                                      listen: false,
                                    ).signOut();
                                    if (!context.mounted) return;
                                    Navigator.of(context).pushAndRemoveUntil(
                                      MaterialPageRoute(
                                        builder: (_) => const SignInScreen(),
                                      ),
                                      (route) => false,
                                    );
                                  }
                                : _load,
                            icon: Icon(
                              _error!.contains('session has expired')
                                  ? Icons.login_rounded
                                  : Icons.refresh_rounded,
                            ),
                            label: Text(
                              _error!.contains('session has expired')
                                  ? 'Sign in'
                                  : 'Retry',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  const Text(
                    'Selected Order',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: KartColors.line),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.receipt_long_rounded,
                          color: KartColors.muted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _orders.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  child: Text(
                                    order == null
                                        ? 'No orders available for support'
                                        : 'Order #${order.orderReference}',
                                  ),
                                )
                              : DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _selectedOrderId,
                                    isExpanded: true,
                                    items: _orders
                                        .map(
                                          (item) => DropdownMenuItem(
                                            value: item.id,
                                            child: Text(
                                              'Order #${item.orderReference}',
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (value) => setState(
                                      () => _selectedOrderId = value,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (order != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      order.pickupLocation,
                      style: const TextStyle(
                        color: KartColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  const Text(
                    'Issue Type',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: KartColors.canvas,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedIssue,
                        isExpanded: true,
                        items: _issueLabels.entries
                            .map(
                              (entry) => DropdownMenuItem(
                                value: entry.key,
                                child: Text(entry.value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedIssue = value);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Message',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _messageController,
                    maxLines: 4,
                    maxLength: 1000,
                    decoration: InputDecoration(
                      hintText: 'Please describe the issue...',
                      filled: true,
                      fillColor: KartColors.canvas,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.all(16),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed:
                          _submitting ||
                              _loading ||
                              _selectedOrderId == null ||
                              _error != null
                          ? null
                          : _handleSubmit,
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                                semanticsLabel: 'Submitting request',
                              ),
                            )
                          : const Text('Submit Request'),
                    ),
                  ),
                  if (_requests.isEmpty && _error == null && !_loading)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: Text('No support requests yet.'),
                    ),
                  if (_requests.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    const Text(
                      'Your requests',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    for (final request in _requests)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(request.reference),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Order #${request.orderReference} • ${_issueLabels[request.issueType] ?? request.issueType}',
                            ),
                            Text(request.message),
                            if (request.resolution case final response?) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Resolution: $response',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            Text(request.status),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
    );
  }
}
