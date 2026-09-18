import 'package:isar/isar.dart';

part 'session.g.dart';

@collection
class Session {
  Id id = Isar.autoIncrement;

  /// 'focus' | 'rest' | 'workout' | 'sleep'
  @Index()
  late String type;

  @Index()
  late DateTime startedAt;

  DateTime? endedAt;

  /// Completed timer time, excluding pauses. Null for records from older versions.
  int? activeSeconds;

  /// Stable across restart/retry; null for legacy and manually created records.
  /// Repository checks this key inside the same transaction as summary updates.
  @Index(type: IndexType.hash)
  String? executionId;

  /// Civil date -> active seconds. Null when historical pause timing is unknown.
  String? activeDaySecondsJson;

  @ignore
  int get durationSeconds =>
      (activeSeconds ?? (endedAt ?? startedAt).difference(startedAt).inSeconds)
          .clamp(0, 2147483647);

  @Index()
  late DateTime localDate;

  @Index(type: IndexType.hash)
  late String deviceId;

  @Index(type: IndexType.hash)
  String? navigatorRouteId;

  String? navigatorTargetType;

  double? navigatorTargetValue;

  bool? navigatorVoiceEnabled;

  List<String> tags = [];

  String? note;

  DateTime createdAt = DateTime.now().toUtc();

  DateTime updatedAt = DateTime.now().toUtc();
}
