import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/core/firebase/firebase_initializer.dart';
import 'package:life_app/providers/online_services_policy.dart';
import 'package:life_app/services/analytics/analytics_service.dart';

class _FakeCore extends FirebasePlatform {
  int initializations = 0;
  int appReads = 0;
  @override
  List<FirebaseAppPlatform> get apps {
    appReads++;
    return [];
  }

  @override
  Future<FirebaseAppPlatform> initializeApp(
      {String? name, FirebaseOptions? options}) async {
    initializations++;
    return FirebaseAppPlatform(name ?? defaultFirebaseAppName, options!);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'local startup skips Firebase, remains available for an explicit feature',
      () async {
    final previous = Firebase.delegatePackingProperty;
    final core = _FakeCore();
    Firebase.delegatePackingProperty = core;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      Firebase.delegatePackingProperty = previous;
      debugDefaultTargetPlatformOverride = null;
    });
    expect(
        await FirebaseInitializer.ensureInitialized(
            policy: const OnlineServicesPolicy()),
        isNull);
    expect(core.initializations, 0);
    expect(core.appReads, 0);
    expect(FirebaseInitializer.isAvailable, isTrue);
    final enabled = await FirebaseInitializer.ensureInitialized(
        policy: const OnlineServicesPolicy(accounts: true));
    expect(enabled, isNotNull);
    expect(core.initializations, 1);
    expect(
        await FirebaseInitializer.ensureInitialized(
            policy: const OnlineServicesPolicy()),
        isNull);
    expect(
        await FirebaseInitializer.ensureInitialized(
            policy: const OnlineServicesPolicy(remoteConfig: true)),
        same(enabled));
    expect(core.initializations, 1);
  });

  test('disabled telemetry never reads Firebase even with existing consent',
      () async {
    final previous = Firebase.delegatePackingProperty;
    final core = _FakeCore();
    Firebase.delegatePackingProperty = core;
    final handler = FlutterError.onError;
    addTearDown(() {
      Firebase.delegatePackingProperty = previous;
      AnalyticsService.setTestConsent(const AnalyticsConsent.disabled());
    });
    const consent =
        AnalyticsConsent(analytics: true, crashlytics: true, performance: true);
    await AnalyticsService.init(
        policy: const OnlineServicesPolicy(), initialConsent: consent);
    await AnalyticsService.updateConsent(consent);
    await AnalyticsService.logEvent('offline_start');
    await AnalyticsService.setUserProperty('source', 'local');
    await AnalyticsService.setUserId('preserved-user');
    await AnalyticsService.recordError(
        StateError('example'), StackTrace.current);
    await AnalyticsService.recordFlutterError(
        FlutterErrorDetails(exception: StateError('example')));
    expect(
        await AnalyticsService.traceAsync('local_backup', () async => 42), 42);
    expect(core.initializations, 0);
    expect(core.appReads, 0);
    expect(FlutterError.onError, same(handler));
  });

  test('telemetry availability is distinct from account and purchase switches',
      () {
    expect(const OnlineServicesPolicy().requiresFirebase, isFalse);
    expect(
        const OnlineServicesPolicy(purchases: true).requiresFirebase, isFalse);
    expect(
        const OnlineServicesPolicy(telemetry: true).requiresFirebase, isTrue);
    expect(const OnlineServicesPolicy(remoteConfig: true).requiresFirebase,
        isTrue);
    expect(const OnlineServicesPolicy(accounts: true).telemetry, isFalse);
    expect(
        const OnlineServicesPolicy(
                sync: true, buddyRewards: true, community: true)
            .requiresFirebase,
        isFalse);
  });
}
