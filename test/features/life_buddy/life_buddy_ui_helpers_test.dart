import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/life_buddy/life_buddy_models.dart';
import 'package:life_app/features/life_buddy/life_buddy_ui_helpers.dart';
import 'package:life_app/l10n/app_localizations.dart';

void main() {
  group('decor localization helpers', () {
    const item = DecorItem(
      id: 'bed_basic',
      slot: DecorSlot.bed,
      name: 'Fallback Name',
      description: 'Fallback Description',
      costCoins: 0,
      unlockLevel: 1,
    );

    test('uses localized copy when key exists', () {
      final l10n = AppLocalizations.testing(
        locale: const Locale('ko'),
        translations: const {
          'lifebuddy_decor_bed_basic_name': '로컬 이름',
          'lifebuddy_decor_bed_basic_description': '로컬 설명',
        },
      );

      expect(decorItemName(item, l10n), '로컬 이름');
      expect(decorItemDescription(item, l10n), '로컬 설명');
    });

    test('falls back to catalog copy when key is missing', () {
      final l10n = AppLocalizations.testing(
        locale: const Locale('en'),
        translations: const {},
      );

      expect(decorItemName(item, l10n), item.name);
      expect(decorItemDescription(item, l10n), item.description);
    });
  });
}
