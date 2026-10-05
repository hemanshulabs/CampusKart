import '../../../core/admin/campus_reconciliation_payment.dart';
import '../../../core/auth/campus_api_client.dart';

/// Administrator payment reconciliation data; the server owns state rules.
class AdminPaymentRepository {
  AdminPaymentRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<List<CampusReconciliationPayment>> list(
    String token, {
    String? status,
  }) => _apiClient.getReconciliationPayments(token, status: status);

  Future<CampusReconciliationPayment> update(
    String token,
    String orderId, {
    required String status,
    String? reference,
    required String reason,
  }) {
    if (reason.trim().length < 3) {
      throw ArgumentError.value(reason, 'reason', 'Audit reason is required');
    }
    return _apiClient.updateReconciliationPayment(
      token,
      orderId,
      status: status,
      reference: reference?.trim(),
      reason: reason.trim(),
    );
  }
}
