import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/services/journal/journal_reminder_service.dart';

void main() {
  const nine = TimeOfDay(hour: 21, minute: 0);

  group('nextReminderAt', () {
    test('fires tonight when today is still open', () {
      final next = JournalReminderService.nextReminderAt(
        now: DateTime(2026, 12, 19, 18),
        time: nine,
        dayStartHour: 4,
        closedToday: false,
      );
      expect(next, DateTime(2026, 12, 19, 21));
    });

    test('moves to tomorrow once today\'s line is written', () {
      final next = JournalReminderService.nextReminderAt(
        now: DateTime(2026, 12, 19, 18),
        time: nine,
        dayStartHour: 4,
        closedToday: true,
      );
      expect(next, DateTime(2026, 12, 20, 21));
    });

    test('after the reminder time it is tomorrow either way', () {
      for (final closed in [true, false]) {
        final next = JournalReminderService.nextReminderAt(
          now: DateTime(2026, 12, 19, 22),
          time: nine,
          dayStartHour: 4,
          closedToday: closed,
        );
        expect(next, DateTime(2026, 12, 20, 21));
      }
    });

    test('a line written after midnight closes the evening before only', () {
      // 1 AM on the 20th is still the 19th with a 4 AM start; tonight's
      // reminder is for the 20th, so it stays.
      final next = JournalReminderService.nextReminderAt(
        now: DateTime(2026, 12, 20, 1),
        time: nine,
        dayStartHour: 4,
        closedToday: true,
      );
      expect(next, DateTime(2026, 12, 20, 21));
    });
  });

  test('isDayClosed looks for a line on the current day', () {
    final entries = [
      JournalEntry(
        id: 'a',
        date: DateTime(2026, 12, 19, 20),
        mood: 'great',
        sleepHours: 7,
      ),
    ];
    expect(
      JournalReminderService.isDayClosed(
        entries,
        now: DateTime(2026, 12, 19, 21),
        dayStartHour: 4,
      ),
      isTrue,
    );
    expect(
      JournalReminderService.isDayClosed(
        entries,
        now: DateTime(2026, 12, 20, 9),
        dayStartHour: 4,
      ),
      isFalse,
    );
  });
}
