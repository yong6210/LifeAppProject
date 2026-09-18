import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/life_buddy/life_buddy_models.dart';
import 'package:life_app/features/life_buddy/life_buddy_service.dart';

void main() {
  final service = LifeBuddyService();

  group('LifeBuddyService mood evaluation', () {
    test('missing or brief records never penalize the companion', () {
      for (final minutes in [0, 1, 10, 59]) {
        expect(
            service.evaluateMood(
                focusMinutes: minutes, sleepMinutes: 0, restMinutes: 0),
            LifeBuddyMood.steady);
      }
    });

    test('timer duration and proportions never become a health rating', () {
      for (final amounts in [
        [180, 360, 110],
        [120, 340, 40],
        [900, 0, 0],
        [0, 900, 0]
      ]) {
        expect(
            service.evaluateMood(
                focusMinutes: amounts[0],
                sleepMinutes: amounts[1],
                restMinutes: amounts[2]),
            LifeBuddyMood.steady);
      }
    });
  });

  group('LifeBuddyService buffs', () {
    test('aggregates buffs from equipped decor', () {
      const loadout = RoomLoadout(
        equipped: {
          DecorSlot.bed: 'bed_basic',
          DecorSlot.accent: 'plant_companion',
        },
      );
      final buffs = service.aggregateBuffs(loadout);
      expect(buffs[LifeBuffType.sleepQualityBonus], closeTo(0.04, 1e-6));
      expect(buffs[LifeBuffType.restRecoveryMultiplier], closeTo(0.03, 1e-6));
    });

    test('effectiveMultiplier returns base plus aggregate', () {
      const loadout = RoomLoadout(
        equipped: {
          DecorSlot.desk: 'desk_focus',
          DecorSlot.wall: 'poster_motivation',
        },
      );
      final multiplier = service.effectiveMultiplier(
        LifeBuffType.focusXpMultiplier,
        loadout,
      );
      expect(multiplier, closeTo(1.08, 1e-6));
    });

    test('aggregateCollectionBuffs sums owned decor buffs', () {
      final totals = service.aggregateCollectionBuffs({
        'bed_basic',
        'plant_companion',
      });
      expect(totals[LifeBuffType.sleepQualityBonus], closeTo(0.04, 1e-6));
      expect(totals[LifeBuffType.restRecoveryMultiplier], closeTo(0.03, 1e-6));
    });

    test('aggregateCollectionBuffs ignores unknown or duplicate ids', () {
      final totals = service.aggregateCollectionBuffs([
        'desk_focus',
        'desk_focus',
        'unknown_item',
      ]);
      expect(totals[LifeBuffType.focusXpMultiplier], closeTo(0.05, 1e-6));
      expect(totals.containsKey(LifeBuffType.sleepQualityBonus), isFalse);
    });
  });

  group('LifeBuddyService upcomingDecor', () {
    test('returns items above current level in ascending order', () {
      final items = service.upcomingDecor(currentLevel: 2, limit: 3);
      expect(items, hasLength(3));
      expect(items.first.id, 'poster_motivation');
      expect(items.first.unlockLevel, greaterThan(2));
      expect(
        items[1].unlockLevel,
        greaterThanOrEqualTo(items.first.unlockLevel),
      );
    });

    test('honors limit parameter and allows unlimited when <= 0', () {
      final limited = service.upcomingDecor(currentLevel: 4, limit: 1);
      expect(limited, hasLength(1));
      final unlimited = service.upcomingDecor(currentLevel: 4, limit: 0);
      expect(unlimited.length, greaterThanOrEqualTo(limited.length));
    });
  });
}
