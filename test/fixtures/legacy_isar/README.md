`life_app_3.1.0.isar.gz` is a real database written by `isar 3.1.0+1` (the
version the app shipped before moving to SQLite) with the old model schemas,
gzipped. `legacy_isar_migration_test.dart` checks that its data moves into
SQLite unchanged. Values written (dates as UTC instants; local dates were
written with the time zone set to Asia/Seoul):

- sessions 7 (focus, tags, note) and 9 (workout, navigator fields, no end)
- settings id 0 (dark, ko, presets, notification prefs, backup history)
- routine 3 (two steps)
- daily summaries 11 and 12
- change logs 21 (processed) and 22 (pending)
- Life Buddy id 0 (level 4, two equipped slots)
