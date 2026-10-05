import '../../../core/admin/campus_managed_account.dart';
import '../../../core/auth/campus_account.dart';
import '../../../core/auth/campus_api_client.dart';

class AdminAccountsSnapshot {
  const AdminAccountsSnapshot({
    required this.accounts,
    required this.currentAccount,
  });

  final List<CampusManagedAccount> accounts;
  final CampusAccount currentAccount;
}

/// Account-management data. The server owns approval and self-change policy.
class AdminAccountRepository {
  AdminAccountRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<AdminAccountsSnapshot> load(
    String sessionToken, {
    String? status,
  }) async {
    final results = await Future.wait<Object>([
      _apiClient.getManagedAccounts(sessionToken, status: status),
      _apiClient.getCurrentAccount(sessionToken),
    ]);
    return AdminAccountsSnapshot(
      accounts: results[0] as List<CampusManagedAccount>,
      currentAccount: results[1] as CampusAccount,
    );
  }

  Future<CampusManagedAccount> update(
    String sessionToken,
    String clerkUserId, {
    required String role,
    required String status,
    required String reason,
    String? supplierId,
  }) {
    if (reason.trim().length < 3) {
      throw ArgumentError.value(reason, 'reason', 'Audit reason is required');
    }
    if (role == 'supplier' && (supplierId?.trim().isNotEmpty != true)) {
      throw ArgumentError.value(
        supplierId,
        'supplierId',
        'Supplier ID is required',
      );
    }
    return _apiClient.updateManagedAccount(
      sessionToken,
      clerkUserId,
      role: role,
      status: status,
      supplierId: role == 'supplier' ? supplierId?.trim() : null,
      reason: reason.trim(),
    );
  }
}
