import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/sleep/sleep_report_store.dart';
import '../test/support/sleep_report_journey.dart';

class _NamespacedPreferences extends Fake implements SharedPreferences {
  _NamespacedPreferences(this.inner, this.prefix);
  final SharedPreferences inner;
  final String prefix;
  @override
  String? getString(String key) => inner.getString('$prefix$key');
  @override
  Future<void> reload() => inner.reload();
  @override
  Future<bool> setString(String key, String value) =>
      inner.setString('$prefix$key', value);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native morning report: explicit unknown, edit, reload, delete',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final prefix = 'sleep_report_qa_${DateTime.now().microsecondsSinceEpoch}_';
    final store = SleepReportStore(
        preferences: () async => _NamespacedPreferences(prefs, prefix));
    try {
      final language =
          defaultTargetPlatform == TargetPlatform.iOS ? 'ko' : 'en';
      await pumpSleepReports(tester, store, language);
      await exerciseSleepReportJourney(tester, store,
          reloadPreferences: prefs.reload);
      debugPrint(
          'SLEEP_REPORT_NATIVE: $language unknown save, explicit date/time '
          'edit, native prefs reload after each mutation, cancel/delete passed');
    } finally {
      await prefs.remove('$prefix${SleepReportStore.storageKey}');
    }
  });
}
