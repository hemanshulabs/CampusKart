import 'dart:async';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/notifications/campus_notification.dart';
import '../../core/notifications/push_notifications.dart';
import '../auth/sign_in_screen.dart';
import 'data/notification_repository.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    this.repository,
    this.sessionToken,
    this.push,
  });

  final NotificationRepository? repository;
  final PushNotifications? push;
  final Future<String> Function()? sessionToken;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final NotificationRepository _repository;
  final Set<String> _markingRead = {};
  List<CampusNotification> _notifications = const [];
  bool _loading = true;
  String? _error;
  bool _enablingPush = false;
  late final _push = widget.push ?? PushNotifications.instance;
  bool _fetching = false;
  bool _reload = false;

  bool _refreshIfVisible() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return false;
    if (_fetching) {
      _reload = true;
    } else {
      unawaited(_loadNotifications());
    }
    return true;
  }

  @override
  void dispose() {
    if (_push.refreshVisibleInbox == _refreshIfVisible) {
      _push.refreshVisibleInbox = null;
    }
    super.dispose();
  }

  Future<void> _enablePush() async {
    setState(() => _enablingPush = true);
    try {
      await _push.refresh(request: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Push notifications enabled.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is CampusApiException
                  ? error.message
                  : 'Unable to enable push notifications. Please retry.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _enablingPush = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _push.refreshVisibleInbox = _refreshIfVisible;
    _repository = widget.repository ?? NotificationRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadNotifications());
  }

  Future<String> _token() async {
    final provider = widget.sessionToken;
    if (provider != null) return provider();
    final auth = ClerkAuth.of(context, listen: false);
    return (await auth.sessionToken()).jwt;
  }

  Future<void> _loadNotifications() async {
    if (!mounted || _fetching) return;
    _fetching = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final notifications = await _repository.list(await _token());
      if (!mounted) return;
      setState(() => _notifications = notifications);
    } on CampusApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.statusCode == 401
              ? 'Your session has expired. Sign in again to view your notifications.'
              : 'Notifications are temporarily unavailable. Retry when the service is ready.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error =
              'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
        });
      }
      debugPrint('CampusKart notifications failed: $error');
    } finally {
      _fetching = false;
      if (mounted) setState(() => _loading = false);
      if (mounted && _reload) {
        _reload = false;
        unawaited(_loadNotifications());
      }
    }
  }

  Future<void> _markRead(CampusNotification notification) async {
    if (notification.isRead || !_markingRead.add(notification.id)) return;
    try {
      await _repository.markRead(await _token(), notification.id);
      if (!mounted) return;
      setState(() {
        _notifications = _notifications
            .map(
              (item) => item.id == notification.id
                  ? CampusNotification(
                      id: item.id,
                      orderId: item.orderId,
                      title: item.title,
                      body: item.body,
                      isRead: true,
                      createdAt: item.createdAt,
                    )
                  : item,
            )
            .toList(growable: false);
      });
    } on CampusApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (error) {
      debugPrint('CampusKart notification read update failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to mark this update as read. Reconnect and tap it again.',
            ),
          ),
        );
      }
    } finally {
      _markingRead.remove(notification.id);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        IconButton(
          onPressed: _enablingPush ? null : _enablePush,
          tooltip: 'Enable Android push notifications',
          icon: const Icon(Icons.notifications_active_outlined),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _loadNotifications,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading notifications',
              ),
            )
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(hasScrollBody: false, child: _buildError()),
              ],
            )
          : _notifications.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 180),
                Icon(
                  Icons.notifications_none_rounded,
                  size: 64,
                  color: KartColors.muted,
                  semanticLabel: 'No notifications',
                ),
                SizedBox(height: 16),
                Center(child: Text('No order updates yet')),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: _notifications.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, index) => _buildCard(_notifications[index]),
            ),
    ),
  );

  Widget _buildError() {
    final isExpired = _error!.contains('session has expired');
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
              semanticLabel: isExpired
                  ? 'Session expired'
                  : 'Notifications unavailable',
            ),
            const SizedBox(height: 14),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: KartColors.muted, height: 1.45),
            ),
            const SizedBox(height: 18),
            FilledButton.tonalIcon(
              onPressed: isExpired
                  ? () async {
                      await ClerkAuth.of(context, listen: false).signOut();
                      if (!mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const SignInScreen()),
                        (route) => false,
                      );
                    }
                  : _loadNotifications,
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

  Widget _buildCard(CampusNotification notification) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => _markRead(notification),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: notification.isRead
            ? KartColors.surface
            : KartColors.primary.withValues(alpha: 0.05),
        border: Border.all(
          color: notification.isRead
              ? KartColors.line
              : KartColors.primary.withValues(alpha: 0.3),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            notification.isRead
                ? Icons.notifications_none_rounded
                : Icons.notifications_active_rounded,
            color: notification.isRead ? KartColors.ink : KartColors.primary,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notification.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  notification.body,
                  style: const TextStyle(color: KartColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  _formatDate(notification.createdAt),
                  style: const TextStyle(fontSize: 11, color: KartColors.muted),
                ),
              ],
            ),
          ),
          if (!notification.isRead)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 4),
              child: Semantics(
                label: 'Unread notification',
                child: const Icon(
                  Icons.circle,
                  size: 8,
                  color: KartColors.primary,
                ),
              ),
            ),
        ],
      ),
    ),
  );

  String _formatDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year} • ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}
