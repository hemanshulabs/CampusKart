import '../../../core/admin/campus_supplier_organization.dart';
import '../../../core/auth/campus_api_client.dart';

/// Supplier-organization review data. Server authorization remains decisive.
class AdminSupplierRepository {
  AdminSupplierRepository({CampusApiClient? apiClient})
    : _apiClient = apiClient ?? CampusApiClient();

  final CampusApiClient _apiClient;

  Future<List<CampusSupplierOrganization>> list(
    String sessionToken, {
    String? status,
  }) => _apiClient.getSupplierOrganizations(sessionToken, status: status);

  Future<CampusSupplierOrganization> register(
    String sessionToken, {
    required String name,
    required String contactName,
    required String contactEmail,
    required String reason,
  }) {
    if (name.trim().length < 2 || reason.trim().length < 3) {
      throw ArgumentError('Supplier name and audit reason are required.');
    }
    return _apiClient.createSupplierOrganization(
      sessionToken,
      name: name.trim(),
      contactName: contactName.trim(),
      contactEmail: contactEmail.trim(),
      reason: reason.trim(),
    );
  }

  Future<CampusSupplierOrganization> setStatus(
    String sessionToken,
    String supplierId, {
    required String status,
    required String reason,
  }) {
    if (reason.trim().length < 3) {
      throw ArgumentError.value(reason, 'reason', 'Audit reason is required');
    }
    return _apiClient.updateSupplierOrganizationStatus(
      sessionToken,
      supplierId,
      status: status,
      reason: reason.trim(),
    );
  }
}
