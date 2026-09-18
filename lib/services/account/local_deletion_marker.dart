import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Outside SharedPreferences so partial cleanup cannot erase the retry request.
class LocalDeletionMarker {
  LocalDeletionMarker({Future<Directory> Function()? directory})
      : _directory = directory ?? getApplicationSupportDirectory;
  final Future<Directory> Function() _directory;

  Future<File> _file() async =>
      File(p.join((await _directory()).path, 'local_deletion_pending_v1'));

  Future<bool> isPending() async => (await _file()).exists();

  Future<void> request() async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final staged = File('${file.path}.tmp');
    try {
      await staged.writeAsString('delete-local-records-v1', flush: true);
      await staged.rename(file.path);
    } catch (_) {
      try {
        if (await staged.exists()) await staged.delete();
      } catch (_) {
        // An incomplete staging file is never treated as a deletion request.
      }
      rethrow;
    }
  }

  Future<void> complete() async {
    final file = await _file();
    if (await file.exists()) await file.delete();
  }
}
