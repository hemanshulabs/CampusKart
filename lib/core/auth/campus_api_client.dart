import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/runtime_config.dart';
import '../catalog/catalog_product.dart';
import '../catalog/catalog_category.dart';
import '../catalog/campus_supplier_product.dart';
import '../catalog/campus_catalog_review_product.dart';
import '../admin/campus_managed_account.dart';
import '../admin/campus_supplier_organization.dart';
import '../admin/campus_admin_catalog.dart';
import '../admin/campus_reconciliation_payment.dart';
import '../admin/campus_audit_event.dart';
import '../cart/campus_cart.dart';
import '../orders/campus_order.dart';
import '../domain/campus_order_status_event.dart';
import '../notifications/campus_notification.dart';
import 'campus_account.dart';

class CampusApiException implements Exception {
  const CampusApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class CampusApiClient {
  CampusApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<CampusAccount> getCurrentAccount(String sessionToken) async {
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/me'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );

    Map<String, dynamic> body = const {};
    if (response.body.isNotEmpty) {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    }

    if (response.statusCode != 200) {
      throw CampusApiException(switch (response.statusCode) {
        401 => 'Your session has expired. Please sign in again.',
        403 => 'Your CampusKart account is not approved for access.',
        503 => 'CampusKart is not ready yet. Please try again later.',
        _ => body['error'] as String? ?? 'Unable to verify CampusKart access.',
      }, statusCode: response.statusCode);
    }

    return CampusAccount.fromJson(body);
  }

  Future<List<CatalogCategory>> getCategories(String sessionToken) async {
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/catalog/categories'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load catalog categories.',
        statusCode: response.statusCode,
      );
    }
    return (body['categories'] as List<dynamic>)
        .map((item) => CatalogCategory.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<List<CampusProduct>> getProducts(
    String sessionToken, {
    String query = '',
    String? categoryId,
    int limit = 24,
    int offset = 0,
  }) async {
    final queryParameters = <String, String>{
      if (query.trim().isNotEmpty) 'query': query.trim(),
      if (categoryId != null && categoryId.isNotEmpty) 'categoryId': categoryId,
      'limit': '$limit',
      'offset': '$offset',
    };
    final response = await _client.get(
      Uri.parse(
        '${RuntimeConfig.apiBaseUrl}/catalog/products',
      ).replace(queryParameters: queryParameters),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );

    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load the campus catalog.',
        statusCode: response.statusCode,
      );
    }

    return (body['products'] as List<dynamic>)
        .map((item) => CampusProduct.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<CampusProduct> getProduct(
    String sessionToken,
    String productId,
  ) async {
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/catalog/products/$productId'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load this product.',
        statusCode: response.statusCode,
      );
    }
    return CampusProduct.fromJson(body['product'] as Map<String, dynamic>);
  }

  Future<List<CampusSupplierProduct>> getSupplierProducts(
    String sessionToken,
  ) async {
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/supplier/products'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load supplier products.',
        statusCode: response.statusCode,
      );
    }
    return (body['products'] as List<dynamic>? ?? const [])
        .map(
          (item) =>
              CampusSupplierProduct.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<String> uploadSupplierProductImage(
    String sessionToken, {
    required Uint8List bytes,
    required String contentType,
  }) async {
    final response = await _client.post(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/supplier/products/image'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': contentType,
      },
      body: bytes,
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to upload product photo.',
        statusCode: response.statusCode,
      );
    }
    final imageUrl = body['imageUrl'] as String?;
    if (imageUrl == null || imageUrl.trim().isEmpty) {
      throw const CampusApiException(
        'Upload succeeded without a usable image link.',
      );
    }
    return imageUrl.trim();
  }

  Future<CampusSupplierProduct> createSupplierProduct(
    String sessionToken, {
    required String name,
    required String categoryId,
    required int priceMinor,
    required String unit,
    required int stockQuantity,
    String? description,
    String? imageUrl,
  }) async {
    final response = await _client.post(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/supplier/products'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'name': name,
        'categoryId': categoryId,
        'priceMinor': priceMinor,
        'unit': unit,
        'stockQuantity': stockQuantity,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        if (imageUrl != null && imageUrl.trim().isNotEmpty)
          'imageUrl': imageUrl.trim(),
      }),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to create supplier product.',
        statusCode: response.statusCode,
      );
    }
    return CampusSupplierProduct.fromJson(
      body['product'] as Map<String, dynamic>,
    );
  }

  Future<CampusSupplierProduct> updateSupplierProduct(
    String sessionToken,
    String productId, {
    String? name,
    String? categoryId,
    int? priceMinor,
    String? unit,
    int? stockQuantity,
    String? description,
    String? imageUrl,
  }) async {
    final payload = <String, dynamic>{};
    if (name != null) payload['name'] = name;
    if (categoryId != null) payload['categoryId'] = categoryId;
    if (priceMinor != null) payload['priceMinor'] = priceMinor;
    if (unit != null) payload['unit'] = unit;
    if (stockQuantity != null) payload['stockQuantity'] = stockQuantity;
    if (description != null) payload['description'] = description;
    if (imageUrl != null) payload['imageUrl'] = imageUrl;

    final response = await _client.patch(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/supplier/products/$productId'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to update supplier product.',
        statusCode: response.statusCode,
      );
    }
    return CampusSupplierProduct.fromJson(
      body['product'] as Map<String, dynamic>,
    );
  }

  Future<List<CampusCatalogReviewProduct>> getCatalogReviewProducts(
    String sessionToken,
  ) async {
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/admin/catalog/review'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load the catalog review queue.',
        statusCode: response.statusCode,
      );
    }
    return (body['products'] as List<dynamic>? ?? const [])
        .map(
          (item) =>
              CampusCatalogReviewProduct.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<CampusCatalogReviewProduct> reviewCatalogProduct(
    String sessionToken,
    String productId,
    String action,
  ) async {
    final response = await _client.patch(
      Uri.parse(
        '${RuntimeConfig.apiBaseUrl}/admin/catalog/products/$productId/review',
      ),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'action': action}),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to update catalog review status.',
        statusCode: response.statusCode,
      );
    }
    return CampusCatalogReviewProduct.fromJson(
      body['product'] as Map<String, dynamic>,
    );
  }

  Future<List<CampusManagedAccount>> getManagedAccounts(
    String sessionToken, {
    String? status,
  }) async {
    final uri = Uri.parse(
      '${RuntimeConfig.apiBaseUrl}/admin/accounts',
    ).replace(queryParameters: status == null ? null : {'status': status});
    final response = await _client.get(
      uri,
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load CampusKart accounts.',
        statusCode: response.statusCode,
      );
    }
    return (body['accounts'] as List<dynamic>? ?? const [])
        .map(
          (item) => CampusManagedAccount.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<CampusManagedAccount> updateManagedAccount(
    String sessionToken,
    String clerkUserId, {
    required String role,
    required String status,
    required String reason,
    String? supplierId,
  }) async {
    final response = await _client.patch(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/admin/accounts/$clerkUserId'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'role': role,
        'status': status,
        'supplierId': role == 'supplier' ? supplierId : null,
        'reason': reason,
      }),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to update this account.',
        statusCode: response.statusCode,
      );
    }
    return CampusManagedAccount.fromJson(
      body['account'] as Map<String, dynamic>,
    );
  }

  Future<List<CampusSupplierOrganization>> getSupplierOrganizations(
    String sessionToken, {
    String? status,
  }) async {
    final uri = Uri.parse(
      '${RuntimeConfig.apiBaseUrl}/admin/suppliers',
    ).replace(queryParameters: status == null ? null : {'status': status});
    final response = await _client.get(
      uri,
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load supplier organizations.',
        statusCode: response.statusCode,
      );
    }
    return (body['suppliers'] as List<dynamic>? ?? const [])
        .map(
          (item) =>
              CampusSupplierOrganization.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<CampusSupplierOrganization> createSupplierOrganization(
    String sessionToken, {
    required String name,
    String? contactName,
    String? contactEmail,
    required String reason,
  }) async {
    final response = await _client.post(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/admin/suppliers'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'name': name,
        'contactName': contactName,
        'contactEmail': contactEmail,
        'reason': reason,
      }),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw CampusApiException(
        body['error'] as String? ??
            'Unable to register the supplier organization.',
        statusCode: response.statusCode,
      );
    }
    return CampusSupplierOrganization.fromJson(
      body['supplier'] as Map<String, dynamic>,
    );
  }

  Future<CampusSupplierOrganization> updateSupplierOrganizationStatus(
    String sessionToken,
    String supplierId, {
    required String status,
    required String reason,
  }) async {
    final response = await _client.patch(
      Uri.parse(
        '${RuntimeConfig.apiBaseUrl}/admin/suppliers/$supplierId/status',
      ),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'status': status, 'reason': reason}),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ??
            'Unable to update supplier approval status.',
        statusCode: response.statusCode,
      );
    }
    return CampusSupplierOrganization.fromJson(
      body['supplier'] as Map<String, dynamic>,
    );
  }

  Future<List<CampusAdminCatalogProduct>> getAdminCatalogProducts(
    String sessionToken, {
    String? status,
    String? query,
  }) async {
    final parameters = <String, String>{};
    if (status != null) {
      parameters['status'] = status;
    }
    if (query?.trim().isNotEmpty == true) {
      parameters['query'] = query!.trim();
    }
    final response = await _client.get(
      Uri.parse(
        '${RuntimeConfig.apiBaseUrl}/admin/catalog/products',
      ).replace(queryParameters: parameters.isEmpty ? null : parameters),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load catalog management data.',
        statusCode: response.statusCode,
      );
    }
    return (body['products'] as List<dynamic>? ?? const [])
        .map(
          (item) =>
              CampusAdminCatalogProduct.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<List<CampusReconciliationPayment>> getReconciliationPayments(
    String sessionToken, {
    String? status,
  }) async {
    final response = await _client.get(
      Uri.parse(
        '${RuntimeConfig.apiBaseUrl}/admin/payments',
      ).replace(queryParameters: status == null ? null : {'status': status}),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load payment records.',
        statusCode: response.statusCode,
      );
    }
    return (body['payments'] as List<dynamic>? ?? const [])
        .map(
          (item) => CampusReconciliationPayment.fromJson(
            item as Map<String, dynamic>,
          ),
        )
        .toList(growable: false);
  }

  Future<CampusReconciliationPayment> updateReconciliationPayment(
    String sessionToken,
    String orderId, {
    required String status,
    String? reference,
    required String reason,
  }) async {
    final response = await _client.patch(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/admin/payments/$orderId'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'status': status,
        'reference': reference,
        'reason': reason,
      }),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to update payment record.',
        statusCode: response.statusCode,
      );
    }
    return CampusReconciliationPayment.fromJson(
      body['payment'] as Map<String, dynamic>,
    );
  }

  Future<List<CampusAuditEvent>> getAuditEvents(
    String sessionToken, {
    String? source,
    String? query,
  }) async {
    final parameters = <String, String>{'limit': '100'};
    if (source != null && source != 'all') parameters['source'] = source;
    if (query?.trim().isNotEmpty == true) parameters['query'] = query!.trim();
    final response = await _client.get(
      Uri.parse(
        '${RuntimeConfig.apiBaseUrl}/admin/audit',
      ).replace(queryParameters: parameters),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load audit records.',
        statusCode: response.statusCode,
      );
    }
    return (body['events'] as List<dynamic>? ?? const [])
        .map((item) => CampusAuditEvent.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<CampusAdminCategory>> getAdminCategories(
    String sessionToken,
  ) async {
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/admin/catalog/categories'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load catalog categories.',
        statusCode: response.statusCode,
      );
    }
    return (body['categories'] as List<dynamic>? ?? const [])
        .map(
          (item) => CampusAdminCategory.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<CampusAdminCategory> createAdminCategory(
    String sessionToken, {
    required String name,
    required String reason,
  }) async {
    final response = await _client.post(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/admin/catalog/categories'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'name': name, 'reason': reason}),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to create category.',
        statusCode: response.statusCode,
      );
    }
    return CampusAdminCategory.fromJson(
      body['category'] as Map<String, dynamic>,
    );
  }

  Future<CampusAdminCategory> updateAdminCategoryStatus(
    String sessionToken,
    String categoryId, {
    required bool isActive,
    required String reason,
  }) async {
    final response = await _client.patch(
      Uri.parse(
        '${RuntimeConfig.apiBaseUrl}/admin/catalog/categories/$categoryId',
      ),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'isActive': isActive, 'reason': reason}),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to update category status.',
        statusCode: response.statusCode,
      );
    }
    return CampusAdminCategory.fromJson(
      body['category'] as Map<String, dynamic>,
    );
  }

  Future<List<CampusCatalogHistoryEvent>> getCatalogProductHistory(
    String sessionToken,
    String productId,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '${RuntimeConfig.apiBaseUrl}/admin/catalog/products/$productId/history',
      ),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load product history.',
        statusCode: response.statusCode,
      );
    }
    return (body['events'] as List<dynamic>? ?? const [])
        .map(
          (item) =>
              CampusCatalogHistoryEvent.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<CampusCart> getCart(String sessionToken) async {
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/cart'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    return _parseCartResponse(response);
  }

  Future<CampusCart> updateCartItem(
    String sessionToken,
    String productId,
    int quantity,
  ) async {
    final response = await _client.put(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/cart/items/$productId'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'quantity': quantity}),
    );
    return _parseCartResponse(response);
  }

  Future<CampusCart> removeCartItem(
    String sessionToken,
    String productId,
  ) async {
    final response = await _client.delete(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/cart/items/$productId'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    return _parseCartResponse(response);
  }

  Future<CampusCart> clearCart(String sessionToken) async {
    final response = await _client.delete(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/cart'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    return _parseCartResponse(response);
  }

  Future<CampusOrder> placeOrder(
    String sessionToken,
    String idempotencyKey,
  ) async {
    final response = await _client.post(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/orders'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'idempotencyKey': idempotencyKey}),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to place your order.',
        statusCode: response.statusCode,
      );
    }
    return CampusOrder.fromJson(body['order'] as Map<String, dynamic>);
  }

  Future<List<CampusOrder>> getOrders(
    String sessionToken, {
    String? status,
    String? supplierId,
    String? from,
    String? to,
    String? issue,
  }) async {
    final queryParameters = <String, String>{};
    if (status?.isNotEmpty == true) queryParameters['status'] = status!;
    if (supplierId?.isNotEmpty == true) {
      queryParameters['supplierId'] = supplierId!;
    }
    if (from?.isNotEmpty == true) queryParameters['from'] = from!;
    if (to?.isNotEmpty == true) queryParameters['to'] = to!;
    if (issue?.isNotEmpty == true) queryParameters['issue'] = issue!;
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/orders').replace(
        queryParameters: queryParameters.isEmpty ? null : queryParameters,
      ),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load your orders.',
        statusCode: response.statusCode,
      );
    }
    return (body['orders'] as List<dynamic>? ?? const [])
        .map((item) => CampusOrder.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<List<CampusOrderStatusEvent>> getOrderHistory(
    String sessionToken,
    String orderId,
  ) async {
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/orders/$orderId/history'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load order history.',
        statusCode: response.statusCode,
      );
    }
    return (body['events'] as List<dynamic>? ?? const [])
        .map(
          (item) =>
              CampusOrderStatusEvent.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<CampusOrder> getOrder(String sessionToken, String orderId) async {
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/orders/$orderId'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load this order.',
        statusCode: response.statusCode,
      );
    }
    return CampusOrder.fromJson(body['order'] as Map<String, dynamic>);
  }

  Future<CampusOrder> updateOrderStatus(
    String sessionToken,
    String orderId,
    String status, {
    String? reason,
    String? supplierId,
    bool collected = false,
  }) async {
    final response = await _client.patch(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/orders/$orderId/status'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'status': status,
        'reason': reason,
        'supplierId': ?supplierId,
        if (collected) 'collected': true,
      }),
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to update this order.',
        statusCode: response.statusCode,
      );
    }
    return CampusOrder.fromJson(body['order'] as Map<String, dynamic>);
  }

  Future<List<CampusNotification>> getNotifications(String sessionToken) async {
    final response = await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/notifications'),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load notifications.',
        statusCode: response.statusCode,
      );
    }
    return (body['notifications'] as List<dynamic>? ?? const [])
        .map(
          (item) => CampusNotification.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<void> markNotificationRead(
    String sessionToken,
    String notificationId,
  ) async {
    final response = await _client.patch(
      Uri.parse(
        '${RuntimeConfig.apiBaseUrl}/notifications/$notificationId/read',
      ),
      headers: {
        'Authorization': 'Bearer $sessionToken',
        'Accept': 'application/json',
      },
    );
    if (response.statusCode != 200) {
      final body = response.body.isEmpty
          ? const <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to update notification.',
        statusCode: response.statusCode,
      );
    }
  }

  CampusCart _parseCartResponse(http.Response response) {
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to update your basket.',
        statusCode: response.statusCode,
      );
    }
    return CampusCart.fromJson(body);
  }
}
