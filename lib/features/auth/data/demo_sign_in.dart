import 'package:flutter/foundation.dart';

import '../../../core/config/runtime_config.dart';

// Optional debug-build shortcuts for existing Clerk identifiers only.
// No credentials, authorization decisions or role claims come from this map.
String signInIdentifier(
  String input, {
  bool debug = kDebugMode,
  String key = RuntimeConfig.clerkPublishableKey,
  Map<String, String> emails = const {
    'staff': String.fromEnvironment('DEMO_STAFF_EMAIL'),
    'supplier': String.fromEnvironment('DEMO_SUPPLIER_EMAIL'),
    'supplier2': String.fromEnvironment('DEMO_SUPPLIER2_EMAIL'),
    'admin': String.fromEnvironment('DEMO_ADMIN_EMAIL'),
  },
}) {
  final value = input.trim();
  if (!debug || !key.startsWith('pk_test_')) return value;
  final match = RegExp(
    r'^(staff|supplier|supplier2|admin)(?:@demo\.test)?$',
  ).firstMatch(value.toLowerCase());
  final email = emails[match?.group(1)];
  return email == null || email.isEmpty ? value : email;
}
