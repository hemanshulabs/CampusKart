class RuntimeConfig {
  const RuntimeConfig._();

  static const clerkPublishableKey = String.fromEnvironment(
    'CLERK_PUBLISHABLE_KEY',
  );

  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000/api/v1',
  );

  static bool get clerkConfigured => clerkPublishableKey.isNotEmpty;
}
