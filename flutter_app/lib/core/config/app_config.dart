// lib/core/config/app_config.dart

/// Runtime configuration injected via --dart-define at build time.
/// Example:
///   flutter run --dart-define=API_BASE_URL=https://api.fitforge.app/v1
class AppConfig {
  AppConfig._();

  // ── API ────────────────────────────────────────────────────
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000/v1',
  );

  // ── CDN ────────────────────────────────────────────────────
  static const String cdnBaseUrl = String.fromEnvironment(
    'CDN_BASE_URL',
    defaultValue: 'https://localhost',
  );

  // ── RevenueCat ─────────────────────────────────────────────
  static const String revenuecatApiKeyAndroid = String.fromEnvironment(
    'REVENUECAT_API_KEY_ANDROID',
    defaultValue: '',
  );

  static const String revenuecatApiKeyIos = String.fromEnvironment(
    'REVENUECAT_API_KEY_IOS',
    defaultValue: '',
  );

  // ── AdMob ──────────────────────────────────────────────────
  static const String admobAppIdAndroid = String.fromEnvironment(
    'ADMOB_APP_ID_ANDROID',
    defaultValue: 'ca-app-pub-3940256099942544~3347511713', // test
  );

  static const String admobAppIdIos = String.fromEnvironment(
    'ADMOB_APP_ID_IOS',
    defaultValue: 'ca-app-pub-3940256099942544~1458002511', // test
  );

  // ── Feature flags ──────────────────────────────────────────
  static const bool enableAiFeatures = bool.fromEnvironment(
    'ENABLE_AI',
    defaultValue: true,
  );

  static const bool enableHealthIntegration = bool.fromEnvironment(
    'ENABLE_HEALTH',
    defaultValue: true,
  );
}
