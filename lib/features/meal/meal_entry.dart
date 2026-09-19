/// A user's food/portion note, without inferred nutrition or timer sessions.
enum MealKind { unspecified, breakfast, lunch, dinner, snack }

class MealEntry {
  const MealEntry({
    required this.id,
    required this.food,
    required this.eatenAt,
    required this.recordedAt,
    this.portion,
    this.kind = MealKind.unspecified,
    this.revision = 0,
  });

  final String id;
  final String food;
  final String? portion;
  final MealKind kind;
  final DateTime eatenAt;
  final DateTime recordedAt;
  final int revision;

  String? validateAt(DateTime now) {
    if (id.isEmpty ||
        food.trim().isEmpty ||
        food.length > 120 ||
        (portion?.length ?? 0) > 240) {
      return 'meal_invalid_food';
    }
    if (eatenAt.isAfter(now) || eatenAt.isBefore(DateTime(2000))) {
      return 'meal_invalid_time';
    }
    return null;
  }

  MealEntry withRevision(int value) => MealEntry(
      id: id,
      food: food.trim(),
      portion: portion?.trim().isEmpty == true ? null : portion?.trim(),
      kind: kind,
      eatenAt: eatenAt,
      recordedAt: recordedAt,
      revision: value);

  Map<String, dynamic> toJson() => {
        'id': id,
        'food': food,
        'portion': portion,
        'kind': kind.name,
        'eatenAt': eatenAt.toUtc().toIso8601String(),
        'recordedAt': recordedAt.toUtc().toIso8601String(),
        'revision': revision,
      };

  factory MealEntry.fromJson(Map<String, dynamic> json) {
    final entry = MealEntry(
      id: json['id'] as String,
      food: json['food'] as String,
      portion: json['portion'] as String?,
      kind: MealKind.values.byName(json['kind'] as String),
      eatenAt: DateTime.parse(json['eatenAt'] as String),
      recordedAt: DateTime.parse(json['recordedAt'] as String),
      revision: json['revision'] as int,
    );
    if (entry.id.isEmpty ||
        entry.revision < 1 ||
        entry.food.trim().isEmpty ||
        entry.food.length > 120 ||
        (entry.portion?.length ?? 0) > 240) {
      throw const FormatException('Invalid meal entry');
    }
    return entry;
  }
}
