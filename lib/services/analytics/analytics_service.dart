import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:life_app/providers/online_services_policy.dart';

/// Lightweight consent container for analytics and diagnostics collection.
class AnalyticsConsent {
  const AnalyticsConsent({
    required this.analytics,
    required this.crashlytics,
    required this.performance,
  });

  const AnalyticsConsent.disabled()
      : analytics = false,
        crashlytics = false,
        performance = false;

  final bool analytics;
  final bool crashlytics;
  final bool performance;

  AnalyticsConsent copyWith({
    bool? analytics,
    bool? crashlytics,
    bool? performance,
  }) {
    return AnalyticsConsent(
      analytics: analytics ?? this.analytics,
      crashlytics: crashlytics ?? this.crashlytics,
      performance: performance ?? this.performance,
    );
  }
}

/// Centralised analytics facade to keep instrumentation code consistent.
class AnalyticsService {
  AnalyticsService._();

  static bool _enabled = const OnlineServicesPolicy.fromEnvironment().telemetry;

  static bool _initialized = false;
  static AnalyticsConsent _consent = const AnalyticsConsent.disabled();
  static FirebaseAnalytics? _analytics;

  static void Function(String, Map<String, Object?> parameters)? _testObserver;

  /// Allows tests to observe analytics traffic without touching Firebase.
  @visibleForTesting
  static void setTestObserver(
    void Function(String, Map<String, Object?> parameters)? observer,
  ) {
    _testObserver = observer;
  }

  @visibleForTesting
  static void setTestConsent(AnalyticsConsent consent) {
    _consent = consent;
  }

  /// Initializes Firebase Analytics/Crashlytics hooks. Call once on app start.
  static Future<void> init({
    AnalyticsConsent? initialConsent,
    OnlineServicesPolicy policy = const OnlineServicesPolicy.fromEnvironment(),
  }) async {
    _enabled = policy.telemetry;
    if (!_enabled) return;
    if (_initialized) return;

    if (Firebase.apps.isEmpty) {
      // Firebase failed to initialise; skip analytics.
      return;
    }

    _analytics = FirebaseAnalytics.instance;
    // Build enablement and user consent are separate. No build flag grants consent.
    _consent = initialConsent ?? const AnalyticsConsent.disabled();

    await _applyConsent();

    final previousErrorHandler = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      previousErrorHandler?.call(details);
      unawaited(recordFlutterError(details));
    };

    _initialized = true;
  }

  static AnalyticsConsent get consent => _consent;

  /// Updates telemetry consent; call whenever user preferences change.
  static Future<void> updateConsent(AnalyticsConsent consent) async {
    _consent = consent;
    await _applyConsent();
  }

  static Future<void> _applyConsent() async {
    if (!_enabled || Firebase.apps.isEmpty) return;
    try {
      await _analytics?.setAnalyticsCollectionEnabled(_consent.analytics);
    } catch (error, stack) {
      debugPrint('Analytics consent update failed (analytics): $error');
      if (_consent.crashlytics) {
        unawaited(
          recordError(
            error,
            stack,
            reason: 'setAnalyticsCollectionEnabled failed',
            fatal: false,
          ),
        );
      }
    }

    try {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
        _consent.crashlytics,
      );
    } catch (error) {
      debugPrint('Analytics consent update failed (crashlytics): $error');
    }
  }

  /// Logs an analytics event respecting consent and Firebase availability.
  static Future<void> logEvent(
    String name, [
    Map<String, Object?> parameters = const <String, Object?>{},
  ]) async {
    _testObserver?.call(name, parameters);
    if (!_enabled || !_consent.analytics || name.trim().isEmpty) {
      return;
    }
    if (!_initialized || _analytics == null) {
      // Drop events while unavailable; never replay them after later consent.
      return;
    }
    try {
      final sanitized = _sanitizeParameters(parameters);
      await _analytics!.logEvent(name: name, parameters: sanitized);
    } catch (error, stack) {
      if (kDebugMode) {
        debugPrint('Failed to log event $name: $error');
      }
      if (_consent.crashlytics) {
        await recordError(
          error,
          stack,
          reason: 'Analytics logEvent failed for $name',
          fatal: false,
        );
      }
    }
  }

  static Future<void> setUserProperty(String name, String value) async {
    if (!_enabled || !_consent.analytics || name.trim().isEmpty) return;
    if (!_initialized || _analytics == null) {
      return;
    }
    try {
      await _analytics!.setUserProperty(name: name, value: value);
    } catch (error, stack) {
      if (kDebugMode) {
        debugPrint('Failed to set user property $name: $error');
      }
      if (_consent.crashlytics) {
        await recordError(
          error,
          stack,
          reason: 'Analytics setUserProperty failed for $name',
          fatal: false,
        );
      }
    }
  }

  /// Records Flutter framework errors honoring crash reporting consent.
  static Future<void> recordFlutterError(FlutterErrorDetails details) async {
    if (!_enabled ||
        !_initialized ||
        !_consent.crashlytics ||
        Firebase.apps.isEmpty) {
      return;
    }
    try {
      await FirebaseCrashlytics.instance.recordFlutterError(details);
    } catch (reportError) {
      debugPrint('Flutter crash reporting unavailable: $reportError');
    }
  }

  /// Records arbitrary errors such as those caught in runZonedGuarded.
  static Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  }) async {
    if (!_enabled ||
        !_initialized ||
        !_consent.crashlytics ||
        Firebase.apps.isEmpty) {
      return;
    }
    try {
      await FirebaseCrashlytics.instance.recordError(
        error,
        stack,
        fatal: fatal,
        reason: reason,
      );
    } catch (reportError) {
      debugPrint('Crash reporting unavailable: $reportError');
    }
  }

  /// Associates the current Firebase user identifier with analytics & crashlytics.
  static Future<void> setUserId(String? uid, {bool isAnonymous = false}) async {
    if (!_enabled || !_initialized || Firebase.apps.isEmpty) return;
    if (_analytics != null && _consent.analytics) {
      if (uid == null) {
        await _analytics!.setUserId(id: null);
      } else {
        await _analytics!.setUserId(id: uid);
        await _analytics!.setUserProperty(
          name: 'user_type',
          value: isAnonymous ? 'anonymous' : 'authenticated',
        );
      }
    }
    if (_consent.crashlytics) {
      await FirebaseCrashlytics.instance.setUserIdentifier(uid ?? 'guest');
    }
  }

  /// Convenience helper for timing operations without Firebase Performance.
  static Future<T> traceAsync<T>(
    String traceName,
    Future<T> Function() runner,
  ) async {
    final stopwatch = Stopwatch()..start();
    try {
      return await runner();
    } finally {
      stopwatch.stop();
      await logEvent('perf_trace', {
        'trace': traceName,
        'duration_ms': stopwatch.elapsedMilliseconds,
      });
    }
  }

  static Map<String, Object> _sanitizeParameters(
    Map<String, Object?> parameters,
  ) {
    final Map<String, Object> sanitized = <String, Object>{};
    parameters.forEach((key, value) {
      if (value == null) return;
      if (value is num || value is String || value is bool) {
        sanitized[key] = value;
      } else {
        sanitized[key] = value.toString();
      }
    });
    return sanitized;
  }
}
