import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/auth/campus_api_client.dart';
import '../../../core/config/runtime_config.dart';
import '../../orders/domain/campus_support_request.dart';

class AdminSupportRepository {
  AdminSupportRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  Map<String, String> _headers(String token) => {
    'Authorization': 'Bearer $token',
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic>? body;
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is Map<String, dynamic>) body = data;
    } on FormatException {
      // A gateway failure can return an HTML body.
    }
    if (response.statusCode != 200 || body == null) {
      throw CampusApiException(
        body?['error'] as String? ?? 'Support is temporarily unavailable.',
        statusCode: response.statusCode,
      );
    }
    return body;
  }

  Future<List<CampusSupportRequest>> list(String token) async {
    final response = await _client
        .get(
          Uri.parse('${RuntimeConfig.apiBaseUrl}/admin/support'),
          headers: _headers(token),
        )
        .timeout(const Duration(seconds: 20));
    return (_decode(response)['requests'] as List)
        .cast<Map<String, dynamic>>()
        .map(CampusSupportRequest.fromJson)
        .toList();
  }

  Future<CampusSupportRequest> resolve(
    String token,
    String reference,
    String resolution,
  ) async {
    final response = await _client
        .patch(
          Uri.parse(
            '${RuntimeConfig.apiBaseUrl}/admin/support/${Uri.encodeComponent(reference)}/resolve',
          ),
          headers: _headers(token),
          body: jsonEncode({'resolution': resolution}),
        )
        .timeout(const Duration(seconds: 20));
    return CampusSupportRequest.fromJson(
      _decode(response)['request'] as Map<String, dynamic>,
    );
  }
}
