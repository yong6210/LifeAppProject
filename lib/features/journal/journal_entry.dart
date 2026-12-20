import 'package:equatable/equatable.dart';

import 'package:life_app/services/schedule/logical_day.dart';

/// The five moods the journal offers, from worst to best, each drawn as a
/// face. Entries store [code], so they read the same in every language.
///
/// Older versions offered six Korean words (좋아요, 뿌듯해요, 설레요,
/// 피곤해요, 무기력해요, 걱정돼요) and saved the word itself. [parse] maps
/// those onto the nearest of the five.
enum JournalMood {
  awful('awful', 1, 0xFF9A3412, ['최악', '무기력해요']),
  bad('bad', 2, 0xFFC2410C, ['별로', '피곤해요', '걱정돼요']),
  okay('okay', 3, 0xFFA3A3A3, ['보통']),
  good('good', 4, 0xFF22A07A, ['좋음', '좋아요']),
  great('great', 5, 0xFF127A5A, ['최고', '뿌듯해요', '설레요']);

  const JournalMood(this.code, this.score, this.colorValue, this.aliases);

  /// Value saved in the entry.
  final String code;

  /// 1 (awful) to 5 (great).
  final int score;

  /// ARGB color of the face, the same in light and dark mode.
  final int colorValue;

  /// Korean words that older versions saved, and this mood's own label.
  final List<String> aliases;

  bool get positive => score >= 4;
  bool get negative => score <= 2;

  /// Key of the label in the arb files.
  String get labelKey => 'life_mood_$code';

  /// Mood for a saved value: a code (in any case) or a Korean word. Null
  /// for anything else, which is kept and shown as written.
  static JournalMood? parse(String? raw) {
    final value = raw?.trim().toLowerCase();
    if (value == null || value.isEmpty) return null;
    for (final mood in values) {
      if (mood.code == value || mood.aliases.contains(value)) return mood;
    }
    return null;
  }
}

/// Energy levels. Entries store [code], which older versions already used.
/// Energy levels, shown as 낮음 / 보통 / 높음.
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
