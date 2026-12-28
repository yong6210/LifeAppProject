import 'dart:io';

import 'package:life_app/services/db/app_database.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens a fresh SQLite database in a temp folder, using the host's SQLite.
Future<AppDatabase> openTestDatabase(Directory dir) {
  sqfliteFfiInit();
  return AppDatabase.open(
    factory: databaseFactoryFfiNoIsolate,
    path: p.join(dir.path, AppDatabase.fileName),
  );
}
