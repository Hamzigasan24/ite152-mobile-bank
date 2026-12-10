import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig._();

  static const String appName = 'ITE 152.1 Bank';

  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static const String metricsAuthToken = String.fromEnvironment(
    'METRICS_AUTH_TOKEN',
    defaultValue: 'prod-metrics-token',
  );

  static const String themeMode = String.fromEnvironment(
    'THEME_MODE',
    defaultValue: 'light',
  );

  static const String _privacyPolicyOverride = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
  );
  static const String _termsOverride = String.fromEnvironment('TERMS_URL');

  static Uri? get privacyPolicyUri =>
      _legalDocumentUri(_privacyPolicyOverride, '/privacy-policy');

  static Uri? get termsUri => _legalDocumentUri(_termsOverride, '/terms');

  static Uri? _legalDocumentUri(String configured, String path) {
    final override = configured.trim();
    final uri = override.isEmpty
        ? Uri.tryParse(apiBaseUrl)?.resolve(path)
        : Uri.tryParse(override);
    return uri != null && _isAllowedUri(uri) ? uri : null;
  }

  static const Duration requestTimeout = Duration(seconds: 25);

  static bool _isAllowedUri(Uri uri) {
    if (uri.host.isEmpty) return false;
    if (uri.scheme == 'https') return true;
    return uri.scheme == 'http' &&
        kDebugMode &&
        defaultTargetPlatform != TargetPlatform.iOS &&
        const {
          'development',
          'test',
        }.contains(environment.trim().toLowerCase()) &&
        const {'10.0.2.2', '127.0.0.1', 'localhost'}.contains(uri.host);
  }

  static void validateBaseUrl([String url = apiBaseUrl]) {
    final uri = Uri.tryParse(url);
    if (uri == null || !_isAllowedUri(uri)) {
      throw StateError(
        'Use an HTTPS API_BASE_URL. HTTP is limited to local debug hosts.',
      );
    }
  }
}
