import 'package:flutter/foundation.dart';

/// RevenueCat SDK public keys for each platform.
///
/// Store builds must pass the real keys:
/// `--dart-define=REVENUECAT_ANDROID_KEY=...`
/// `--dart-define=REVENUECAT_IOS_KEY=...`
///
/// Debug and profile builds fall back to the RevenueCat Test Store key so the
/// paywall can be tried locally. Release builds never use it: without a real
/// key, purchases stay switched off instead of silently going to the Test
/// Store.
class RevenueCatKeys {
  RevenueCatKeys._();

  static const String _androidFromEnv = String.fromEnvironment(
    'REVENUECAT_ANDROID_KEY',
  );
  static const String _iosFromEnv = String.fromEnvironment('REVENUECAT_IOS_KEY');

  /// Public RevenueCat Test Store key, for local development only.
  static const String _testStoreKey = 'test_TSvBcFkKMdEMgIEDoBnEQnOBKOT';

  static String get androidKey => _resolve(_androidFromEnv);

  static String get iosKey => _resolve(_iosFromEnv);

  static String _resolve(String fromEnvironment) {
    if (fromEnvironment.isNotEmpty) return fromEnvironment;
    return kReleaseMode ? '' : _testStoreKey;
  }

  /// Whether [key] can be used to configure purchases in this build.
  static bool isUsable(String key) {
    if (key.isEmpty || key.startsWith('REPLACE_WITH')) return false;
    // A Test Store key in a store build would send real users' purchases to
    // the Test Store.
    if (kReleaseMode && key.startsWith('test_')) return false;
    return true;
  }
}
