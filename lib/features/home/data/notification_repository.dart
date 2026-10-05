import '../../../core/auth/campus_api_client.dart';
import '../../../core/notifications/campus_notification.dart';

/// Account-scoped in-app order notifications.
class NotificationRepository {
  NotificationRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<List<CampusNotification>> list(String sessionToken) =>
      _apiClient.getNotifications(sessionToken);

  Future<void> markRead(String sessionToken, String notificationId) =>
      _apiClient.markNotificationRead(sessionToken, notificationId);
}
