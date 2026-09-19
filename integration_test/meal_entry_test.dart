import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/meal/meal_entry_store.dart';
import '../test/support/meal_journey.dart';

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
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
      'native meal create, reuse draft/cancel/save, edit, delete and reload',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final prefix = 'meal_qa_${DateTime.now().microsecondsSinceEpoch}_';
    final store = MealEntryStore(
        preferences: () async => _NamespacedPreferences(prefs, prefix));
    try {
      final language =
          defaultTargetPlatform == TargetPlatform.iOS ? 'ko' : 'en';
      await pumpMeals(tester, store, language);
      await exerciseMealJourney(tester, store);
      // Recreate the store and reload from the native plugin, not a Dart cache.
      final reopened = MealEntryStore(
          preferences: () async => _NamespacedPreferences(
              await SharedPreferences.getInstance(), prefix));
      expect((await reopened.load()).single.food, '국수');
      await pumpMeals(tester, reopened, language);
      if (Platform.isAndroid) await binding.convertFlutterSurfaceToImage();
      await tester.pump(const Duration(milliseconds: 400));
      final bytes = await binding.takeScreenshot('meal_history');
      final directory =
          Directory('${(await getApplicationSupportDirectory()).path}/meal_qa');
      await directory.create(recursive: true);
      final file = File('${directory.path}/meal_history.png');
      await file.writeAsBytes(bytes);
      debugPrint('MEAL_SCREENSHOT: ${file.path}');
      debugPrint(
          'MEAL_NATIVE: $language create, reuse, edit, delete, native reload passed');
    } finally {
      await prefs.remove('$prefix${MealEntryStore.storageKey}');
    }
  });
}
