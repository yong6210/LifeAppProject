import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'package:life_app/services/schedule/schedule_models.dart';

class ScheduleStore {
  ScheduleStore({Uuid? uuid, Future<Directory> Function()? documentsDirBuilder})
    : _uuid = uuid ?? const Uuid(),
      _documentsDirBuilder =
          documentsDirBuilder ?? getApplicationDocumentsDirectory;

  final Uuid _uuid;
  final Future<Directory> Function() _documentsDirBuilder;

  Future<File> _entriesFile() async {
    final dir = await _documentsDirBuilder();
    return File(p.join(dir.path, 'schedule_entries.json'));
  }

  Future<File> _routinesFile() async {
    final dir = await _documentsDirBuilder();
    return File(p.join(dir.path, 'custom_routines.json'));
  }

  Future<List<ScheduleEntry>> loadEntries() async {
    final file = await _entriesFile();
    if (!await file.exists()) {
      return const [];
    }
    final raw = await file.readAsString();
    return decodeScheduleEntries(raw);
  }

  Future<void> saveEntries(List<ScheduleEntry> entries) async {
    final file = await _entriesFile();
    await _writeAtomically(file, encodeScheduleEntries(entries));
  }

  Future<List<CustomRoutine>> loadRoutines() async {
    final file = await _routinesFile();
    if (!await file.exists()) {
      return const [];
    }
    final raw = await file.readAsString();
    return decodeCustomRoutines(raw);
  }

  Future<void> saveRoutines(List<CustomRoutine> routines) async {
    final file = await _routinesFile();
    await _writeAtomically(file, encodeCustomRoutines(routines));
  }

  /// Raw JSON of both files, for the encrypted backup. Missing files are
  /// left out.
  Future<Map<String, String>> exportRaw() async {
    final result = <String, String>{};
    for (final file in [await _entriesFile(), await _routinesFile()]) {
      if (await file.exists()) {
        result[p.basename(file.path)] = await file.readAsString();
      }
    }
    return result;
  }

  /// Restores files produced by [exportRaw]. Unknown names are ignored.
  ///
  /// A restore replaces what is on the device: a file the backup did not
  /// contain is removed, so nothing outside the backup is kept.
  Future<void> importRaw(Map<String, String> files) async {
    for (final file in [await _entriesFile(), await _routinesFile()]) {
      final raw = files[p.basename(file.path)];
      if (raw != null) {
        await _writeAtomically(file, raw);
      } else if (await file.exists()) {
        await file.delete();
      }
    }
  }

  /// Deletes both files, for account deletion.
  Future<void> clear() async {
    for (final file in [await _entriesFile(), await _routinesFile()]) {
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  /// Writes to a temporary file and renames it over the target, so a crash
  /// in the middle of a save cannot leave half-written JSON behind.
  Future<void> _writeAtomically(File target, String contents) async {
    final temp = File('${target.path}.tmp');
    await temp.writeAsString(contents, flush: true);
    await temp.rename(target.path);
  }

  String generateId() => _uuid.v4();
}
