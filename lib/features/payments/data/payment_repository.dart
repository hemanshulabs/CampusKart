import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/auth/campus_api_client.dart';
import '../../../core/config/runtime_config.dart';

class OrderPayment {
  const OrderPayment({
    required this.method,
    required this.status,
    required this.onlineEnabled,
    required this.totalMinor,
    bool? providerConfigured,
    this.orderStatus,
    this.collectedMinor = 0,
    this.awaitingCapture = false,
  }) : providerConfigured = providerConfigured ?? onlineEnabled;
  final String? orderStatus;
  final int collectedMinor;
  final bool awaitingCapture;
  final String method;
  final String status;
  final bool onlineEnabled;
  final bool providerConfigured;
  final int totalMinor;
  factory OrderPayment.fromJson(Map<String, dynamic> data) => OrderPayment(
    collectedMinor: (data['collectedMinor'] as num?)?.toInt() ?? 0,
    orderStatus: data['orderStatus'] as String?,
    awaitingCapture: data['awaitingCapture'] == true,
    method: data['method'] as String,
    status: data['status'] as String,
    onlineEnabled: data['onlineEnabled'] as bool,
    providerConfigured:
        data['providerConfigured'] as bool? ?? data['onlineEnabled'] as bool,
    totalMinor: (data['totalMinor'] as num).toInt(),
  );
}

class PaymentCheckout {
  const PaymentCheckout({
    required this.keyId,
    required this.providerOrderId,
    required this.amountMinor,
  });
  final String keyId;
  final String providerOrderId;
  final int amountMinor;
  factory PaymentCheckout.fromJson(Map<String, dynamic> data) {
    final keyId = data['keyId'];
    final providerOrderId = data['providerOrderId'];
    final amountMinor = data['amountMinor'];
    if (data['currency'] != 'INR' || amountMinor is! int || amountMinor < 100) {
      throw const CampusApiException(
        'Invalid checkout amount or currency. Refresh payment status.',
      );
    }
    if (keyId is! String ||
        !RegExp(r'^rzp_test_[A-Za-z0-9]+$').hasMatch(keyId)) {
      throw const CampusApiException(
        'Only test-mode online payments are supported.',
      );
    }
    if (providerOrderId is! String ||
        !RegExp(r'^order_[A-Za-z0-9]+$').hasMatch(providerOrderId)) {
      throw const CampusApiException(
        'Invalid payment order reference. Refresh payment status.',
      );
    }
    return PaymentCheckout(
      keyId: keyId,
      providerOrderId: providerOrderId,
      amountMinor: amountMinor,
    );
  }
}

class PaymentRepository {
  PaymentRepository({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  Future<OrderPayment> get(String token, String id) async =>
      OrderPayment.fromJson(
        (await _request(token, id))['payment'] as Map<String, dynamic>,
      );
  Future<OrderPayment> sync(String token, String id) async =>
      OrderPayment.fromJson(
        (await _request(token, '$id/sync', body: {}))['payment']
            as Map<String, dynamic>,
      );
  Future<PaymentCheckout> checkout(String token, String id) async =>
      PaymentCheckout.fromJson(
        (await _request(token, '$id/checkout', body: {}))['checkout']
            as Map<String, dynamic>,
      );
  Future<OrderPayment> verify(
    String token,
    String id,
    String paymentId,
    String signature,
  ) async => OrderPayment.fromJson(
    (await _request(
          token,
          '$id/verify',
          body: {'paymentId': paymentId, 'signature': signature},
        ))['payment']
        as Map<String, dynamic>,
  );

  Map<String, dynamic> _decode(http.Response response) {
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is Map<String, dynamic>) return data;
    } on FormatException {
      // Proxies can return an empty or non-JSON response.
    }
    throw CampusApiException(
      'Payment service unavailable. Refresh payment status.',
      statusCode: response.statusCode,
    );
  }

  Future<Map<String, dynamic>> _request(
    String token,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('${RuntimeConfig.apiBaseUrl}/payments/$path');
    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
    final response =
        await (body == null
                ? _client.get(uri, headers: headers)
                : _client.post(uri, headers: headers, body: jsonEncode(body)))
            .timeout(const Duration(seconds: 25));
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw CampusApiException(
        data['error'] as String? ?? 'Payment request failed.',
        statusCode: response.statusCode,
      );
    }
    return data;
  }
}
