import 'package:campus_kart/core/admin/campus_managed_account.dart';
import 'package:campus_kart/core/admin/campus_supplier_organization.dart';
import 'package:campus_kart/core/auth/campus_account.dart';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/features/admin/data/admin_account_repository.dart';
import 'package:campus_kart/features/admin/data/admin_supplier_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdminAccessApiClient extends CampusApiClient {
  String? accountStatusFilter;
  String? updatedAccountReason;
  String? updatedAccountSupplierId;
  String? registeredSupplierReason;
  String? updatedSupplierReason;

  @override
  Future<List<CampusManagedAccount>> getManagedAccounts(
    String sessionToken, {
    String? status,
  }) async {
    accountStatusFilter = status;
    return [
      CampusManagedAccount(
        clerkUserId: 'staff-1',
        role: 'staff',
        status: 'active',
        updatedAt: DateTime.utc(2026, 10, 6),
      ),
    ];
  }

  @override
  Future<CampusAccount> getCurrentAccount(String sessionToken) async =>
      const CampusAccount(
        clerkUserId: 'admin-1',
        role: CampusRole.administrator,
        status: 'active',
      );

  @override
  Future<CampusManagedAccount> updateManagedAccount(
    String sessionToken,
    String clerkUserId, {
    required String role,
    required String status,
    required String reason,
    String? supplierId,
  }) async {
    updatedAccountReason = reason;
    updatedAccountSupplierId = supplierId;
    return CampusManagedAccount(
      clerkUserId: clerkUserId,
      role: role,
      status: status,
      supplierId: supplierId,
      updatedAt: DateTime.utc(2026, 10, 6),
    );
  }

  @override
  Future<CampusSupplierOrganization> createSupplierOrganization(
    String sessionToken, {
    required String name,
    String? contactName,
    String? contactEmail,
    required String reason,
  }) async {
    registeredSupplierReason = reason;
    return CampusSupplierOrganization(
      id: 'supplier-1',
      name: name,
      status: 'pending',
      memberCount: 0,
      updatedAt: DateTime.utc(2026, 10, 6),
    );
  }

  @override
  Future<CampusSupplierOrganization> updateSupplierOrganizationStatus(
    String sessionToken,
    String supplierId, {
    required String status,
    required String reason,
  }) async {
    updatedSupplierReason = reason;
    return CampusSupplierOrganization(
      id: supplierId,
      name: 'Supplier',
      status: status,
      memberCount: 0,
      updatedAt: DateTime.utc(2026, 10, 6),
    );
  }
}

void main() {
  test('account repository loads managed accounts and current admin', () async {
    final api = _FakeAdminAccessApiClient();

    final snapshot = await AdminAccountRepository(
      apiClient: api,
    ).load('token', status: 'active');

    expect(snapshot.accounts.single.clerkUserId, 'staff-1');
    expect(snapshot.currentAccount.clerkUserId, 'admin-1');
    expect(api.accountStatusFilter, 'active');
  });

  test('account changes require reason and supplier assignment', () async {
    final api = _FakeAdminAccessApiClient();
    final repository = AdminAccountRepository(apiClient: api);

    expect(
      () => repository.update(
        'token',
        'staff-1',
        role: 'supplier',
        status: 'active',
        reason: 'Approved',
      ),
      throwsArgumentError,
    );
    expect(api.updatedAccountReason, isNull);

    await repository.update(
      'token',
      'staff-1',
      role: 'supplier',
      status: 'active',
      supplierId: ' supplier-1 ',
      reason: '  Verified contact  ',
    );
    expect(api.updatedAccountSupplierId, 'supplier-1');
    expect(api.updatedAccountReason, 'Verified contact');
  });

  test('supplier approval operations forward trimmed audit reasons', () async {
    final api = _FakeAdminAccessApiClient();
    final repository = AdminSupplierRepository(apiClient: api);

    await repository.register(
      'token',
      name: '  Campus Farm  ',
      contactName: 'Contact',
      contactEmail: 'contact@example.test',
      reason: '  Verified documents  ',
    );
    await repository.setStatus(
      'token',
      'supplier-1',
      status: 'active',
      reason: '  Approved contact  ',
    );

    expect(api.registeredSupplierReason, 'Verified documents');
    expect(api.updatedSupplierReason, 'Approved contact');
  });
}
