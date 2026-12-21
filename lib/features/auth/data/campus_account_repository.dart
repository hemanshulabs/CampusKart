import 'dart:async';

import '../../../core/auth/campus_account.dart';
import '../../../core/auth/campus_api_client.dart';

/// Reads the server-owned role and status after Clerk supplies a session token.
class CampusAccountRepository {
  CampusAccountRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<CampusAccount> current(String sessionToken) =>
      _apiClient.getCurrentAccount(sessionToken);

  /// Retry a timed-out read once on cold starts. Never retry access denials.
  Future<CampusAccount> restore(Future<String> Function() getToken) async {
    const timeout = Duration(seconds: 10);
    Future<CampusAccount> read() async {
      final token = await getToken().timeout(timeout);
      return current(token).timeout(timeout);
    }

    try {
      return await read();
    } on TimeoutException {
      return read();
    }
  }
}
