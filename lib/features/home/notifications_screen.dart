import 'dart:async';

import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/notifications/campus_notification.dart';
import '../../core/notifications/push_notifications.dart';
import '../../core/widgets/kart_ui.dart';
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
        KartToast.success(context, 'Push notifications enabled.');
      }
    } catch (error) {
      if (mounted) {
        KartToast.error(
          context,
          error is CampusApiException
              ? error.message
              : 'Unable to enable push notifications. Please retry.',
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
      if (mounted) KartToast.error(context, error.message);
    } catch (error) {
      debugPrint('CampusKart notification read update failed: $error');
      if (mounted) {
        KartToast.error(
          context,
          'Unable to mark this update as read. Reconnect and tap it again.',
        );
      }
    } finally {
      _markingRead.remove(notification.id);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.canvas,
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
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: const [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: KartStateView(
                    icon: Icons.notifications_none_rounded,
                    semanticLabel: 'No notifications',
                    title: 'No order updates yet',
                    message:
                        'Order status updates and pickup alerts will appear here.',
                  ),
                ),
              ],
            )
          : _buildGroupedList(),
    ),
  );

  Widget _buildGroupedList() {
    final groups = <String, List<CampusNotification>>{};
    for (final item in _notifications) {
      final key = _dateGroupLabel(item.createdAt);
      groups.putIfAbsent(key, () => []).add(item);
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
            child: Text(
              entry.key.toUpperCase(),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: KartColors.muted,
              ),
            ),
          ),
          for (final item in entry.value) ...[
            _buildCard(item),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 6),
        ],
      ],
    );
  }

  String _dateGroupLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${date.day}/${date.month}/${date.year}';
  }

  Widget _buildError() {
    final isExpired = _error!.contains('session has expired');
    return KartStateView(
      icon: isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
      tone: isExpired ? KartTone.warning : KartTone.neutral,
      semanticLabel: isExpired
          ? 'Session expired'
          : 'Notifications unavailable',
      message: _error!,
      actionLabel: isExpired ? 'Sign in' : 'Retry',
      actionIcon: isExpired ? Icons.login_rounded : Icons.refresh_rounded,
      onAction: isExpired
          ? () async {
              await ClerkAuth.of(context, listen: false).signOut();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const SignInScreen()),
                (route) => false,
              );
            }
          : _loadNotifications,
    );
  }

  Widget _buildCard(CampusNotification notification) => KartCard(
    onTap: () => _markRead(notification),
    padding: EdgeInsets.zero,
    color: notification.isRead ? KartColors.surface : KartColors.primarySoft,
    borderColor: notification.isRead
        ? KartColors.line
        : KartColors.primary.withValues(alpha: 0.22),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!notification.isRead)
            Container(width: 4, color: KartColors.primary),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: notification.isRead
                          ? KartColors.subtle
                          : KartColors.surface,
                      borderRadius: BorderRadius.circular(KartRadii.sm),
                    ),
                    child: Icon(
                      notification.isRead
                          ? Icons.notifications_none_rounded
                          : Icons.notifications_active_rounded,
                      color: notification.isRead
                          ? KartColors.inkSoft
                          : KartColors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                notification.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: KartColors.ink,
                                ),
                              ),
                            ),
                            if (!notification.isRead)
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Semantics(
                                  label: 'Unread notification',
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: KartColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          notification.body,
                          style: const TextStyle(
                            color: KartColors.muted,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _formatDate(notification.createdAt),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: KartColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
