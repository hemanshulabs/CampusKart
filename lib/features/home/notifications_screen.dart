import 'package:clerk_flutter/clerk_flutter.dart';
import 'package:flutter/material.dart';

import '../../core/auth/campus_api_client.dart';
import '../../core/config/app_theme.dart';
import '../../core/notifications/campus_notification.dart';
import 'data/notification_repository.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationRepository _repository = NotificationRepository();
  List<CampusNotification> _notifications = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadNotifications());
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = (await ClerkAuth.of(
        context,
        listen: false,
      ).sessionToken()).jwt;
      final notifications = await _repository.list(token);
      if (!mounted) return;
      setState(() => _notifications = notifications);
    } on CampusApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Unable to load notifications.');
      debugPrint('CampusKart notifications failed: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(CampusNotification notification) async {
    if (notification.isRead) return;
    try {
      final token = (await ClerkAuth.of(
        context,
        listen: false,
      ).sessionToken()).jwt;
      await _repository.markRead(token, notification.id);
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
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KartColors.surface,
    appBar: AppBar(title: const Text('Notifications')),
    body: RefreshIndicator(
      onRefresh: _loadNotifications,
      child: _loading
          ? const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading notifications'))
          : _error != null
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildError(),
                ),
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

  Widget _buildError() => Center(
    child: FilledButton.tonalIcon(
      onPressed: _loadNotifications,
      icon: const Icon(Icons.refresh_rounded),
      label: Text(_error!),
    ),
  );

  Widget _buildCard(CampusNotification notification) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => _markRead(notification),
    child: Container(
      padding: const EdgeInsets.all(14),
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
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notification.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  notification.body,
                  style: const TextStyle(color: KartColors.muted),
                ),
                const SizedBox(height: 8),
                Text(
                  _formatDate(notification.createdAt),
                  style: const TextStyle(fontSize: 12, color: KartColors.muted),
                ),
              ],
            ),
          ),
          if (!notification.isRead)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 4),
              child: Semantics(
                label: 'Unread notification',
                child: const Icon(Icons.circle, size: 8, color: KartColors.primary),
              ),
            ),
        ],
      ),
    ),
  );

  String _formatDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year} • ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}
