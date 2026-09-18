# Life App compatibility patch

Source: `flutter_foreground_task` 3.10.0, published on pub.dev by the upstream
[project](https://github.com/Dev-hwang/flutter_foreground_task). The upstream
LICENSE is retained. Runtime `lib/`, `android/`, and `ios/` sources were copied
from that package; examples and generated build artifacts are omitted.

Reason: a real Android API 34 emulator run terminated the app at timer start:
`ForegroundService.registerBroadcastReceiver` called the legacy overload without
an export flag. This is a native process crash, not a catchable Dart scheduling
error. It was absent from tests using timer bridge doubles.

Local changes:

- Internal dynamic callbacks use `RECEIVER_NOT_EXPORTED` on API 33+; earlier
  systems keep the existing receiver overload. Notification callback intents
  are restricted to this app package.
- Android compile SDK 36 and namespace are explicit; remove the obsolete
  manifest package attribute for AGP 8. The repository already applies SDK 36
  and JVM 17 to this dependency.
- Dart SDK upper bound permits Dart 3 while preserving the upstream 2.14 language version. Runtime Dart and iOS sources are unchanged.
- Upstream Dart sources are excluded from local stylistic analysis; the app
  integration remains analyzed and tested.

[Android's API 34 receiver requirement](https://developer.android.com/about/versions/14/behavior-changes-14#runtime-receivers-exported)
is the reference for this targeted fix. This does not certify newer Android
background limits, battery behavior, reboot recovery, notification action taps,
or real-device delivery. Before public release, evaluate migration to a maintained
plugin version and retest the timer/notification/background contracts. Remove
this override when that migration is complete. Do not edit the global pub cache.

Validation: see `docs/review/2026-09-19_full_app_entry_n3b.md` in the host app.
