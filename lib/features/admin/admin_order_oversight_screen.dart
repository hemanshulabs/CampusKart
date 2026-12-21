import '../../core/orders/order_progress.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/auth/clerk_context.dart';
import '../../core/orders/campus_order.dart';
import 'data/admin_order_repository.dart';
import 'domain/admin_order_workflow.dart';
import 'admin_catalog_review_screen.dart';
import 'admin_account_management_screen.dart';
import 'admin_supplier_management_screen.dart';
import 'admin_product_management_screen.dart';
import 'admin_order_management_screen.dart';
import 'admin_payment_reconciliation_screen.dart';
import 'admin_audit_log_screen.dart';
import 'admin_support_screen.dart';
import '../auth/sign_in_screen.dart';
import '../auth/get_started_screen.dart';

class AdminOrderOversightScreen extends StatefulWidget {
  const AdminOrderOversightScreen({
    super.key,
    this.repository,
    this.sessionToken,
    this.signOut,
  });

  final AdminOrderRepository? repository;
  final Future<String> Function()? sessionToken;
  final Future<void> Function()? signOut;

  @override
  State<AdminOrderOversightScreen> createState() =>
      _AdminOrderOversightScreenState();
}

class _AdminOrderOversightScreenState extends State<AdminOrderOversightScreen>
    with OrderUpdates<AdminOrderOversightScreen> {
  late final AdminOrderRepository _repository;
  bool _fetching = false;
  bool _signingOut = false;
  List<CampusOrder> _orders = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    watchOrders(() => _loadOrders(silent: true));
    _repository = widget.repository ?? AdminOrderRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrders());
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = clerkAuthOrNull(context);
    if (auth == null) {
      throw StateError('Clerk authentication is unavailable in this preview.');
    }
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _loadOrders({bool silent = false}) async {
    if (!mounted || _fetching || _advancingOrderId != null || _signingOut) {
      return;
    }
    if (silent && (_loading || _error != null)) return;
    _fetching = true;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final orders = await _repository.list(await _token());
      if (!mounted || (silent && _advancingOrderId != null)) return;
      if (silent) announceChanges(_orders, orders);
      setState(() {
        _orders = orders;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (silent && error is! CampusApiException) return;
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is CampusApiException
            ? switch (error.statusCode) {
                401 =>
                  'Your session has expired. Sign in again to oversee orders.',
                403 =>
                  'Administrator access is unavailable. Contact the CampusKart administrator.',
                _ =>
                  'Order oversight is temporarily unavailable. Retry when the service is ready.',
              }
            : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      });
      debugPrint('CampusKart admin orders failed: $error');
    } finally {
      _fetching = false;
    }
  }

  String? _advancingOrderId;

  Future<void> _advance(CampusOrder order) async {
    if (nextAdminOrderStatus(order.status) == null ||
        _advancingOrderId != null ||
        _signingOut) {
      return;
    }
    setState(() => _advancingOrderId = order.id);
    try {
      final updated = await _repository.advance(
        await _token(),
        order,
        reason: 'Administrator fulfillment update',
      );
      if (mounted) {
        setState(
          () => _orders = [
            for (final item in _orders) item.id == updated.id ? updated : item,
          ],
        );
      }
    } on CampusApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (error) {
      debugPrint('CampusKart administrator order update failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to confirm the status update. Reconnect and refresh orders before trying again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _advancingOrderId = null);
    }
  }

  Future<void> _signOut({bool returnToSignIn = false}) async {
    if (_signingOut || _advancingOrderId != null) return;
    setState(() => _signingOut = true);
    try {
      final signOut = widget.signOut;
      if (signOut != null) {
        await signOut();
      } else {
        await ClerkAuth.of(context, listen: false).signOut();
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) =>
              returnToSignIn ? const SignInScreen() : const GetStartedScreen(),
        ),
        (route) => false,
      );
    } catch (error) {
      debugPrint('CampusKart administrator sign out failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to sign out. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: const Text('Order oversight'),
      backgroundColor: KartColors.surface,
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Administrator tools',
          enabled: !_signingOut,
          onSelected: _openTool,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'support', child: Text('Support requests')),
            PopupMenuItem(value: 'audit', child: Text('Audit log')),
            PopupMenuItem(
              value: 'payments',
              child: Text('Payment reconciliation'),
            ),
            PopupMenuItem(value: 'orders', child: Text('Order management')),
            PopupMenuItem(value: 'products', child: Text('Product management')),
            PopupMenuItem(
              value: 'suppliers',
              child: Text('Supplier approvals'),
            ),
            PopupMenuItem(value: 'accounts', child: Text('Account access')),
            PopupMenuItem(value: 'review', child: Text('Catalog review')),
          ],
        ),
        IconButton(
          tooltip: 'Refresh order oversight',
          onPressed: _loading || _advancingOrderId != null || _signingOut
              ? null
              : _loadOrders,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: OutlinedButton.icon(
          onPressed: _signingOut || _advancingOrderId != null
              ? null
              : () => _signOut(),
          icon: _signingOut
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Signing out',
                  ),
                )
              : const Icon(Icons.logout_rounded),
          label: Text(_signingOut ? 'Signing out...' : 'Sign out'),
        ),
      ),
    ),
    body: RefreshIndicator(
      onRefresh: _loadOrders,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading order oversight',
              ),
            )
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(hasScrollBody: false, child: _buildError()),
              ],
            )
          : _orders.isEmpty
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: const Center(child: Text('No orders to oversee.')),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: _orders.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _card(_orders[index]),
            ),
    ),
  );

  void _openTool(String tool) {
    if (_signingOut) return;
    final Widget screen = switch (tool) {
      'support' => const AdminSupportScreen(),
      'audit' => const AdminAuditLogScreen(),
      'payments' => const AdminPaymentReconciliationScreen(),
      'orders' => const AdminOrderManagementScreen(),
      'products' => const AdminProductManagementScreen(),
      'suppliers' => const AdminSupplierManagementScreen(),
      'accounts' => const AdminAccountManagementScreen(),
      'review' => const AdminCatalogReviewScreen(),
      _ => throw ArgumentError.value(tool, 'tool'),
    };
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  Widget _buildError() {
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
              semanticLabel: 'Order oversight unavailable',
            ),
            const SizedBox(height: 14),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 18),
            FilledButton.tonalIcon(
              onPressed: isExpired
                  ? _signingOut
                        ? null
                        : () => _signOut(returnToSignIn: true)
                  : _loadOrders,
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

  Widget _card(CampusOrder order) {
    final canAdvance =
        order.portions.isEmpty &&
        const [
          'placed',
          'accepted',
          'preparing',
          'ready',
        ].contains(order.status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: KartColors.canvas,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.orderReference,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              _statusChip(order.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${order.pickupLocation} • ${order.formattedTotal}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          if (order.pickupDate != null) Text(order.pickupSchedule),
          if (order.alert != null)
            Text(
              order.alert!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.bold,
              ),
            ),
          OrderProgress(order, showActor: true),
          if (canAdvance) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: FilledButton.tonal(
                onPressed: _advancingOrderId != null || _signingOut
                    ? null
                    : () => _advance(order),
                child: _advancingOrderId == order.id
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Advancing order status',
                        ),
                      )
                    : Text(
                        'Move to ${_nextLabel(order.status)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusChip(String status) => Semantics(
    label: 'Order status: ${_label(status)}',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF17634A).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        _label(status),
        style: const TextStyle(
          color: Color(0xFF17634A),
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    ),
  );
  String _label(String status) => status[0].toUpperCase() + status.substring(1);
  String _nextLabel(String status) => switch (status) {
    'placed' => 'accepted',
    'accepted' => 'preparing',
    'preparing' => 'ready',
    'ready' => 'completed',
    _ => status,
  };
}
