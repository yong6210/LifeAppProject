import 'package:characters/characters.dart';
import 'package:life_app/models/routine.dart';

enum StudyPreference { short, steady, withBreak }

/// A user-selected timer configuration, not a prediction of study output.
class StudyAction {
  const StudyAction(
      {required this.preference,
      required this.focusMinutes,
      required this.restMinutes});

  final StudyPreference preference;
  final int focusMinutes;
  final int restMinutes;
  int get totalMinutes => focusMinutes + restMinutes;
  String get signature => '$focusMinutes:$restMinutes';

  Routine toRoutine(String task) => Routine()
    ..name = task.trim()
    ..steps = [
      RoutineStep()
        ..mode = 'focus'
        ..durationMinutes = focusMinutes,
      if (restMinutes > 0)
        RoutineStep()
          ..mode = 'rest'
          ..durationMinutes = restMinutes,
    ];
}

class StudyActionPlanner {
  static const minMinutes = 2;
  static const maxMinutes = 90;

  static List<StudyAction> all(int availableMinutes) {
    if (availableMinutes < minMinutes || availableMinutes > maxMinutes) {
      throw ArgumentError.value(availableMinutes, 'availableMinutes');
    }
    final options = [
      StudyAction(
          preference: StudyPreference.short,
          focusMinutes: availableMinutes < 5 ? availableMinutes : 5,
          restMinutes: 0),
      StudyAction(
          preference: StudyPreference.steady,
          focusMinutes: availableMinutes,
          restMinutes: 0),
      StudyAction(
          preference: StudyPreference.withBreak,
          focusMinutes: availableMinutes - (availableMinutes >= 10 ? 5 : 1),
          restMinutes: availableMinutes >= 10 ? 5 : 1),
    ];
    final seen = <String>{};
    return options.where((option) => seen.add(option.signature)).toList();
  }

  static List<StudyAction> suggested(int minutes, StudyPreference preference) {
    final options = all(minutes);
    // At short durations, short and steady can be the same configuration.
    final preferred = options.firstWhere(
        (option) => option.preference == preference,
        orElse: () => options.first);
    return [preferred, ...options.where((option) => option != preferred)]
        .take(2)
        .toList();
  }
}

class RecentStudyAction {
  RecentStudyAction(
      {required this.task,
      required this.availableMinutes,
      required this.preference,
      required this.action});

  final String task;
  final int availableMinutes;
  final StudyPreference preference;
  final StudyAction action;

  Map<String, dynamic> toJson() => {
        'version': 1,
        'task': task,
        'availableMinutes': availableMinutes,
        'preference': preference.name,
        'focusMinutes': action.focusMinutes,
        'restMinutes': action.restMinutes,
      };

  factory RecentStudyAction.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1 ||
        json['task'] is! String ||
        (json['task'] as String).characters.length > 120 ||
        json['availableMinutes'] is! int ||
        json['focusMinutes'] is! int ||
        json['restMinutes'] is! int) {
      throw const FormatException('Invalid recent study action');
    }
    final minutes = json['availableMinutes'] as int;
    final preference = StudyPreference.values
        .where((p) => p.name == json['preference'])
        .firstOrNull;
    if (preference == null ||
        minutes < StudyActionPlanner.minMinutes ||
        minutes > StudyActionPlanner.maxMinutes) {
      throw const FormatException('Invalid recent study conditions');
    }
    final matches = StudyActionPlanner.all(minutes).where((option) =>
        option.focusMinutes == json['focusMinutes'] &&
        option.restMinutes == json['restMinutes']);
    if (matches.isEmpty) {
      throw const FormatException('Invalid recent study configuration');
    }
    return RecentStudyAction(
        task: json['task'] as String,
        availableMinutes: minutes,
        preference: preference,
        action: matches.first);
  }
}
