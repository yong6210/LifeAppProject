import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/services/db.dart';
import 'package:life_app/services/db/app_database.dart';

/// The shared local database (see [DB.instance]).
final appDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  return await DB.instance();
});
