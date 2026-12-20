import 'package:equatable/equatable.dart';

import 'package:life_app/services/schedule/logical_day.dart';

/// The six moods the journal offers. Entries store [code], so they read the
/// same in every language. Entries written before codes existed stored the
/// Korean label; [parse] still reads those.
enum JournalMood {
  great('great', '😊', '좋아요', positive: true),
  proud('proud', '😌', '뿌듯해요', positive: true),
  excited('excited', '✨', '설레요', positive: true),
  tired('tired', '😴', '피곤해요'),
  drained('drained', '🥱', '무기력해요'),
  worried('worried', '😟', '걱정돼요');

  const JournalMood(
    this.code,
    this.emoji,
    this.legacyLabel, {
    this.positive = false,
  });

  /// Value saved in the entry.
  final String code;
  final String emoji;

  /// Korean text that older versions saved instead of [code].
  final String legacyLabel;
  final bool positive;

  /// Key of the label in the arb files.
  String get labelKey => 'life_mood_$code';

  /// Mood for a saved value: a code, an older Korean label, or the English
  /// word in any case. Null when the value is none of these.
  static JournalMood? parse(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    final lower = value.toLowerCase();
    for (final mood in values) {
      if (mood.code == lower || mood.legacyLabel == value) return mood;
    }
    return null;
  }
}

/// Energy levels. Entries store [code], which older versions already used.
enum JournalEnergy {
  low('Low'),
  balanced('Balanced'),
  energetic('Energetic');

  const JournalEnergy(this.code);

  final String code;

  String get labelKey => 'life_energy_${name.toLowerCase()}';

  static JournalEnergy? parse(String? raw) {
    final value = raw?.trim().toLowerCase();
    if (value == null || value.isEmpty) return null;
    for (final energy in values) {
      if (energy.code.toLowerCase() == value) return energy;
    }
    return null;
  }
}

/// Day an entry belongs to. A date picked in the form is saved at midnight
/// and is that day; an entry written "now" follows the day start hour, so
/// one written at 1 AM counts for the evening before.
DateTime journalDay(DateTime date, int dayStartHour) {
  final local = date.toLocal();
  final dateOnly =
      local.hour == 0 &&
      local.minute == 0 &&
      local.second == 0 &&
      local.millisecond == 0 &&
      local.microsecond == 0;
  if (dateOnly) return DateTime(local.year, local.month, local.day);
  return logicalDay(local, dayStartHour);
}

/// Simple in-memory representation of a journal entry.
class JournalEntry extends Equatable {
  const JournalEntry({
    required this.id,
    required this.date,
    required this.mood,
    required this.sleepHours,
    this.energyLevel,
    this.notes,
  });

  final String id;
  final DateTime date;

  /// A [JournalMood.code] for entries the app wrote, or free text that an
  /// older version or a restored backup kept.
  final String mood;
  final double sleepHours;
  final String? energyLevel;
  final String? notes;

  JournalEntry copyWith({
    DateTime? date,
    String? mood,
    double? sleepHours,
    String? energyLevel,
    String? notes,
  }) {
    return JournalEntry(
      id: id,
      date: date ?? this.date,
      mood: mood ?? this.mood,
      sleepHours: sleepHours ?? this.sleepHours,
      energyLevel: energyLevel ?? this.energyLevel,
      notes: notes ?? this.notes,
    );
  }

  /// The mood as one of the six options, or null for free text.
  JournalMood? get moodKind => JournalMood.parse(mood);

  JournalEnergy? get energyKind => JournalEnergy.parse(energyLevel);

  @override
  List<Object?> get props => [id, date, mood, sleepHours, energyLevel, notes];

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'mood': mood,
      'sleepHours': sleepHours,
      'energyLevel': energyLevel,
      'notes': notes,
    };
  }

  factory JournalEntry.fromJson(Map<String, dynamic> json) {
    return JournalEntry(
      id: json['id'] as String? ?? '',
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      mood: _normalizeMood(json['mood'] as String?),
      sleepHours: (json['sleepHours'] as num?)?.toDouble() ?? 0,
      energyLevel: json['energyLevel'] as String?,
      notes: json['notes'] as String?,
    );
  }

  /// Older entries saved the Korean label; read them as the code so they
  /// show in the current language.
  static String _normalizeMood(String? raw) {
    final value = raw ?? '';
    return JournalMood.parse(value)?.code ?? value;
  }
}
