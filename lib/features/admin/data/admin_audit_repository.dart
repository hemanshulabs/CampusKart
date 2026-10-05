import '../../../core/admin/campus_audit_event.dart';
import '../../../core/auth/campus_api_client.dart';

/// Read-only administrator audit-log access.
class AdminAuditRepository {
  AdminAuditRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<List<CampusAuditEvent>> search(
    String token, {
    String? source,
    String? query,
  }) => _apiClient.getAuditEvents(token, source: source, query: query);
}
