import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class BedtimeSoundSnapshot {
  BedtimeSoundSnapshot({required this.minutes, this.endsAt}) {
    if (!const [15, 30, 60].contains(minutes)) {
      throw const FormatException('Invalid sound duration');
    }
  }
  final int minutes;
  final DateTime? endsAt;
  Map<String, dynamic> toJson() => {
        'version': 1,
        'minutes': minutes,
        'endsAt': endsAt?.toUtc().toIso8601String(),
      };
  factory BedtimeSoundSnapshot.fromJson(Map<String, dynamic> value) {
    if (value['version'] != 1) {
      throw const FormatException('Invalid sound state');
    }
    return BedtimeSoundSnapshot(
      minutes: value['minutes'] as int,
      endsAt: value['endsAt'] == null
          ? null
          : DateTime.parse(value['endsAt'] as String),
    );
  }
}

class BedtimeSoundStore {
  BedtimeSoundStore({Future<SharedPreferences> Function()? preferences})
      : _preferences = preferences ?? SharedPreferences.getInstance;
  static const key = 'bedtime_sound_v1';
  final Future<SharedPreferences> Function() _preferences;
  Future<BedtimeSoundSnapshot> load() async {
    final value = (await _preferences()).getString(key);
    return value == null
        ? BedtimeSoundSnapshot(minutes: 30)
        : BedtimeSoundSnapshot.fromJson(
            jsonDecode(value) as Map<String, dynamic>);
  }

  Future<void> save(BedtimeSoundSnapshot snapshot) async {
    if (!await (await _preferences())
        .setString(key, jsonEncode(snapshot.toJson()))) {
      throw StateError('Could not save sound settings');
    }
  }
}
