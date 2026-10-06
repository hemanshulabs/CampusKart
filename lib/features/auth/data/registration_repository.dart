import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/auth/campus_api_client.dart';
import '../../../core/config/runtime_config.dart';

class RegistrationAccount {
  const RegistrationAccount({
    required this.role,
    required this.status,
    this.organizationStatus,
  });
  final String role;
  final String status;
  final String? organizationStatus;
  bool get approved =>
      status == 'active' &&
      (role != 'supplier' || organizationStatus == 'active');
  factory RegistrationAccount.fromJson(Map<String, dynamic> json) =>
      RegistrationAccount(
        role: json['role'] as String,
        status: json['status'] as String,
        organizationStatus: json['organizationStatus'] as String?,
      );
}

class RegistrationRepository {
  RegistrationRepository({http.Client? client})
    : _client = client ?? http.Client();
  final http.Client _client;
  Future<RegistrationAccount?> status(String token) async => _read(
    await _client.get(
      Uri.parse('${RuntimeConfig.apiBaseUrl}/registration'),
      headers: _headers(token),
    ),
  );
  Future<RegistrationAccount> submit(
    String token, {
    required String role,
    required String displayName,
    String? organizationName,
  }) async {
    final account = _read(
      await _client.post(
        Uri.parse('${RuntimeConfig.apiBaseUrl}/registration'),
        headers: _headers(token),
        body: jsonEncode({
          'role': role,
          'displayName': displayName.trim(),
          'organizationName': organizationName?.trim(),
        }),
      ),
    );
    if (account == null) {
      throw const CampusApiException(
        'Registration was not saved. Please retry.',
      );
    }
    return account;
  }

  Map<String, String> _headers(String token) => {
    'Authorization': 'Bearer $token',
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };
  RegistrationAccount? _read(http.Response response) {
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw CampusApiException(
        body['error'] as String? ?? 'Unable to load registration.',
        statusCode: response.statusCode,
      );
    }
    return body['account'] == null
        ? null
        : RegistrationAccount.fromJson(body['account'] as Map<String, dynamic>);
  }
}
