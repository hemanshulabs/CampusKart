import '../../core/orders/order_progress.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/auth/clerk_context.dart';
import '../../core/orders/campus_order.dart';
import '../../core/widgets/kart_ui.dart';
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
      throw StateError(
        'Sign-in is unavailable right now. Please reopen the app.',
      );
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
        KartToast.error(context, 'Unable to sign out. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.canvas,
    drawer: _buildDrawer(),
    appBar: AppBar(
      automaticallyImplyLeading: false,
      leading: Builder(
        builder: (scaffoldContext) => IconButton(
          tooltip: 'Open menu',
          icon: const Icon(Icons.menu_rounded),
          onPressed: _signingOut
              ? null
              : () => Scaffold.of(scaffoldContext).openDrawer(),
        ),
      ),
      titleSpacing: 0,
      title: const Text('Order oversight'),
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
    bottomNavigationBar: DecoratedBox(
      decoration: const BoxDecoration(
        color: KartColors.surface,
        border: Border(top: BorderSide(color: KartColors.line, width: 1)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: OutlinedButton.icon(
            onPressed: _signingOut || _advancingOrderId != null
                ? null
                : () => _signOut(),
            style: OutlinedButton.styleFrom(foregroundColor: KartColors.ink),
            icon: _signingOut
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: 'Signing out',
                    ),
                  )
                : const Icon(Icons.logout_rounded, size: 18),
            label: Text(_signingOut ? 'Signing out...' : 'Sign out'),
          ),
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
          ? const CustomScrollView(
              physics: AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: KartStateView(
                    icon: Icons.inbox_outlined,
                    title: 'No orders to oversee.',
                    message:
                        'Active and recent campus orders will appear here for review.',
                  ),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: _orders.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) => _card(_orders[index]),
            ),
    ),
  );

  Widget _buildDrawer() => KartDrawer(
    workspaceLabel: 'Administrator',
    sections: [
      KartDrawerSection(
        heading: 'Orders & support',
        items: [
          KartDrawerItem(
            icon: Icons.dashboard_outlined,
            label: 'Order oversight',
            selected: true,
            onTap: () => Navigator.pop(context),
          ),
          KartDrawerItem(
            icon: Icons.receipt_long_outlined,
            label: 'Order management',
            onTap: () {
              Navigator.pop(context);
              _openTool('orders');
            },
          ),
          KartDrawerItem(
            icon: Icons.support_agent_rounded,
            label: 'Support requests',
            onTap: () {
              Navigator.pop(context);
              _openTool('support');
            },
          ),
        ],
      ),
      KartDrawerSection(
        heading: 'Catalog & access',
        items: [
          KartDrawerItem(
            icon: Icons.rate_review_outlined,
            label: 'Catalog review',
            onTap: () {
              Navigator.pop(context);
              _openTool('review');
            },
          ),
          KartDrawerItem(
            icon: Icons.inventory_2_outlined,
            label: 'Product management',
            onTap: () {
              Navigator.pop(context);
              _openTool('products');
            },
          ),
          KartDrawerItem(
            icon: Icons.storefront_outlined,
            label: 'Supplier approvals',
            onTap: () {
              Navigator.pop(context);
              _openTool('suppliers');
            },
          ),
          KartDrawerItem(
            icon: Icons.people_outline_rounded,
            label: 'Account access',
            onTap: () {
              Navigator.pop(context);
              _openTool('accounts');
            },
          ),
        ],
      ),
      KartDrawerSection(
        heading: 'Finance & audit',
        items: [
          KartDrawerItem(
            icon: Icons.payments_outlined,
            label: 'Payment reconciliation',
            onTap: () {
              Navigator.pop(context);
              _openTool('payments');
            },
          ),
          KartDrawerItem(
            icon: Icons.history_rounded,
            label: 'Audit log',
            onTap: () {
              Navigator.pop(context);
              _openTool('audit');
            },
          ),
        ],
      ),
    ],
    footer: OutlinedButton.icon(
      onPressed: _signingOut || _advancingOrderId != null
          ? null
          : () {
              Navigator.pop(context);
              _signOut();
            },
      icon: const Icon(Icons.logout_rounded, size: 18),
      label: const Text('Sign out'),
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
    return KartStateView(
      icon: isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
      tone: isExpired ? KartTone.warning : KartTone.neutral,
      semanticLabel: 'Order oversight unavailable',
      message: _error!,
      actionLabel: isExpired ? 'Sign in' : 'Retry',
      actionIcon: isExpired ? Icons.login_rounded : Icons.refresh_rounded,
      onAction: isExpired
          ? _signingOut
                ? null
                : () => _signOut(returnToSignIn: true)
          : _loadOrders,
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
    return KartCard(
      padding: const EdgeInsets.all(16),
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
                    fontSize: 15.5,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              _statusChip(order.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${order.pickupLocation} • ${order.formattedTotal}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
          if (order.pickupDate != null) ...[
            const SizedBox(height: 2),
            Text(
              order.pickupSchedule,
              style: const TextStyle(color: KartColors.muted, fontSize: 12.5),
            ),
          ],
          if (order.alert != null) ...[
            const SizedBox(height: 8),
            KartBanner(tone: KartTone.danger, message: order.alert!),
          ],
          const SizedBox(height: 6),
          OrderProgress(order, showActor: true),
          if (canAdvance) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: KartColors.subtle,
                  foregroundColor: KartColors.ink,
                ),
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
                    : Text('Move to ${_nextLabel(order.status)}'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusChip(String status) => KartStatusBadge(
    label: _label(status),
    semanticLabel: 'Order status: ${_label(status)}',
    tone: switch (status) {
      'ready' || 'completed' => KartTone.success,
      'cancelled' || 'rejected' => KartTone.danger,
      'placed' => KartTone.warning,
      _ => KartTone.info,
    },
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
