import '../../../core/auth/campus_account.dart';
import '../../../core/auth/campus_api_client.dart';

/// Reads the server-owned role and status after Clerk supplies a session token.
class CampusAccountRepository {
  CampusAccountRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<CampusAccount> current(String sessionToken) =>
      _apiClient.getCurrentAccount(sessionToken);
}
