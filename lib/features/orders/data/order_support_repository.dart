import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/auth/campus_api_client.dart';
import '../../../core/config/runtime_config.dart';
import '../../../core/orders/campus_order.dart';
import '../domain/campus_support_request.dart';
import 'staff_order_repository.dart';

class OrderSupportSnapshot {
  const OrderSupportSnapshot({required this.orders, required this.requests});

  final List<CampusOrder> orders;
  final List<CampusSupportRequest> requests;
}

/// Data access for the staff order-support flow.
///
/// The server remains responsible for verifying the session and order ownership.
class OrderSupportRepository {
  OrderSupportRepository({
    StaffOrderRepository? ordersRepository,
    http.Client? client,
  }) : _ordersRepository = ordersRepository ?? StaffOrderRepository(),
       _client = client ?? http.Client();

  final StaffOrderRepository _ordersRepository;
  final http.Client _client;

  Future<OrderSupportSnapshot> load(String sessionToken) async {
    final orders = await _ordersRepository.list(sessionToken);
    final requests = await getRequests(sessionToken);
    return OrderSupportSnapshot(orders: orders, requests: requests);
  }

  Future<List<CampusSupportRequest>> getRequests(String sessionToken) async {
    final response = await _client
        .get(
          Uri.parse('${RuntimeConfig.apiBaseUrl}/support'),
          headers: {
            'Authorization': 'Bearer $sessionToken',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 20));
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load support requests.',
        statusCode: response.statusCode,
      );
    }
    return (body['requests'] as List<dynamic>? ?? const [])
        .map(
          (item) => CampusSupportRequest.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  Future<CampusSupportRequest> submit(
    String sessionToken, {
    required String orderId,
    required String issueType,
    required String message,
  }) async {
    final response = await _client
        .post(
          Uri.parse('${RuntimeConfig.apiBaseUrl}/support'),
          headers: {
            'Authorization': 'Bearer $sessionToken',
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'orderId': orderId,
            'issueType': issueType,
            'message': message,
          }),
        )
        .timeout(const Duration(seconds: 20));
    final body = response.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to submit your support request.',
        statusCode: response.statusCode,
      );
    }
    return CampusSupportRequest.fromJson(
      body['request'] as Map<String, dynamic>,
    );
  }
}
