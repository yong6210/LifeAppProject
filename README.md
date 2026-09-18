# Life App

Life App is an offline-first wellness companion built with Flutter. It brings
focus, rest, workout, and sleep experiences into a single timer-centric
workspace with local storage, encrypted database backup flows, lightweight
sync, and foundations for subscription and wearable integrations.

Current default builds keep online accounts, automatic sync, character rewards,
community, remote configuration and purchases disabled. Local records and character
progress remain available. See [local service boundaries](docs/review/2026-09-19_local_account_boundaries.md)
for feature switches. [Startup and offline checks](docs/review/2026-09-19_local_bootstrap_offline.md)
cover Dart initialization and native collection defaults, with remaining Apple/upgrade limits.

## Highlights
- **Multi-mode timer engine** with Pomodoro, micro-break, HIIT, and smart sleep
  plans, background resilience, and notification support (`lib/features/timer/`).
- **Sleep Sound Analysis UI** providing users with insights into their sleep quality, including metrics like restful minutes and loud event counts (`lib/features/sleep/`).
- **Firestore-backed Community Challenges** allowing users to create and join challenges that are synced in real-time across devices. Challenge templates are remotely managed via Firebase Remote Config (`lib/features/community/`).
- **Encrypted database backup & restore** with a separately saved recovery
  code for new backups, allowing restoration without the original device key.
  Older v1 files still need their original device key. Journals, recordings,
  and active timers are excluded. See [portable backup and deletion scope](docs/review/2026-09-19_portable_backup.md).
- **Local record deletion** saves an explicit request, then clears and verifies
  app-owned records, settings, recordings, caches, backup keys and widget values
  before normal startup after the app is fully closed and reopened. Partial
  failure stays blocked for retry. External backups and online accounts are
  excluded. See [deletion scope and verification](docs/review/2026-09-19_local_data_deletion.md).
- **Lightweight sync** via Firestore that reconciles settings and daily summary
  buckets per device using change logs (`lib/core/firebase/`).
- **Subscription-ready UX** using RevenueCat with cached premium state and
  paywall variants (`lib/services/subscription/`).

## Architecture
- **Frameworks:** Flutter 3.x, Dart 3.x, Riverpod 2.x, Firebase.
- **Local data:** Isar collections for sessions, settings, routines, summaries,
  and change logs (`lib/repositories/`).
- **Sync layer:** 
  - `FirestoreSyncService` debounces uploads from change logs and
  fetches remote settings/daily summaries on demand.
  - `CommunityRepository` provides real-time synchronization of community challenges using Firestore streams.
- **Remote Config:** Challenge templates and other feature flags are managed via Firebase Remote Config for dynamic updates.
- **Services:** Modular wrappers for analytics, remote config, notifications,
  background guards, audio, and diagnostics (`lib/services/`).
- **Presentation:** Feature modules under `lib/features/` with Riverpod
  providers mediating state and business logic (`lib/providers/`).

## Project Layout
- `lib/main.dart` – App bootstrap, localization, and home shell.
- `lib/features/` – Timer, backup, stats, journal, onboarding, subscription, community, and sleep feature scopes.
  - `lib/features/community/community_repository.dart` - Firestore logic for challenges.
  - `lib/features/sleep/sleep_analysis_detail_page.dart` - Detailed sleep analysis UI.
  - `lib/features/timer/widgets/sleep_analysis_result_card.dart` - Sleep summary card on the timer page.
- `lib/providers/` – Riverpod providers for auth, sync, sessions, settings,
  backup, feature flags, diagnostics, and accessibility.
- `lib/services/` – Shared services (audio, analytics, notifications, remote
  config, background, database, subscription, backup).
- `lib/models/` – Isar data models and generated adapters.
- `test/` – Unit and widget tests, including coverage for sleep analysis UI and timer functionalities.

## Key Documentation
- **Current replanning (2026-09-18, Draft v2):** [All-day product plan](docs/product_features.md) and [delivery backlog](docs/strategy/2026-09_lifebuddy_delivery_plan.md). The user vision connects meals, calendars, exercise/routes, bedtime and wake-up. The previous focus-only proposal was not adopted. These documents describe planned work; the architecture and feature inventory above describe the existing codebase. March strategy documents below are historical references.
- `docs/README.md` - Documentation hub and writing rules
- `README.md` - Project overview, architecture, and testing
- `TODO.md` - Active checklist for upcoming work
- `docs/release_readiness.md` - Release checklist, signing, and CI guidance
- `docs/product_features.md` - Product feature roadmap
- `docs/community_challenges.md` - Community challenges expansion plan
- `docs/privacy_sleep_sound.md` - Sleep sound analysis privacy notes
- `docs/design_review.md` - UI/UX review notes
- `docs/strategy/2026-03_product_design_direction.md` - Product/design direction and phased scope
- `docs/strategy/2026-03_routine_planning_design_blueprint.md` - Planning/design execution blueprint
- `docs/strategy/2026-03_lifebuddy_routine_master_strategy.md` - Lifebuddy-first product/design/growth master strategy
- `docs/strategy/2026-03_lifebuddy_routine_detailed_spec.md` - Detailed product spec (screen/state/copy/event)
- `docs/strategy/2026-03_lifebuddy_routine_wireframe_text_spec.md` - Wireframe text spec (screen block layout)
- `docs/strategy/2026-03_lifebuddy_home_copy_ko_en.md` - Home/LifeBuddy copy deck (ko/en)
- `docs/review/README.md` - Review workspace index (dated workstreams)

## Development toolchain

Use Flutter **3.35.3** (the version in `.flutter-version`) and **JDK 17**.
CI reads the same version file. Install the SDK separately if your global Flutter
is a different version; the project wrapper does not change global settings.

```shell
export LIFEAPP_FLUTTER_ROOT=/absolute/path/to/flutter-3.35.3
# macOS automatically selects an installed JDK 17. To override, or on Linux:
export LIFEAPP_JAVA_HOME=/absolute/path/to/jdk-17
tool/flutterw pub get --enforce-lockfile
tool/flutterw analyze --no-pub
tool/flutterw test --no-pub
tool/flutterw build apk --debug --flavor dev --dart-define=FLAVOR=dev --no-pub
tool/flutterw build ios --simulator --debug --no-codesign --flavor dev --dart-define=FLAVOR=dev --no-pub
```

The wrapper also accepts Flutter from `PATH` if it matches `.flutter-version`.
`android/gradle/gradle-daemon-jvm.properties` requires an installed JDK 17 for
Gradle itself, including IDE builds. It does not automatically download a JDK.
Android constrains `home_widget`'s dynamic Glance dependency to 1.1.1 in
`android/build.gradle.kts`; reassess this constraint when upgrading the widget
plugin or Android toolchain. Debug/simulator builds do not establish release
signing readiness or device alarm reliability.

## Testing
- Process-death deletion/restore QA uses a **separate synthetic-data harness**,
  never the participant app. See [process restart and audio verification](docs/review/2026-09-19_process_deletion_and_audio.md)
  and the [current observation runbook](docs/strategy/2026-09_lifebuddy_first_observation_runbook.md) for the ordinary APK.
- After changing `Session` fields, regenerate its Isar adapter with:
  ```shell
  LIFEAPP_FLUTTER_ROOT=/absolute/path/to/flutter-3.35.3 python3 tool/generate_session_schema.py
  ```
  This uses a temporary Dart package because the vendored Isar generator needs
  analyzer 8 while the pinned Flutter test toolchain needs analyzer below 8.
  The app's dependency overrides and lockfile are preserved. The root
  `build_runner` dependency conflict is still unresolved for other models.
- Run all tests:
  ```shell
  tool/flutterw test
  ```
- Focused suites cover timer controller behaviour (`test/timer/`), encrypted
  backup workflows (`test/backup_service_test.dart`), and the sleep analysis card UI (`test/features/timer/sleep_analysis_card_test.dart`).
- When adding new UI components, especially those dependent on Riverpod providers, follow the pattern in `sleep_analysis_card_test.dart` for creating isolated, testable widgets.

## Roadmap & Open Work
The list below is historical. Use the current product plan and delivery backlog linked above for implementation priorities. Previously checked items are not evidence that the current working tree passes verification.

- **Completed:**
  - **DND prompt for focus mode:** Verified existing implementation in `timer_page.dart`.
  - **Text-to-speech cues for workout mode:** Verified existing implementation in `timer_controller.dart`.
  - **Sleep sound analysis UI:** Implemented summary card and detail page.
  - **Community challenges backend sync:** Migrated from local seed data to a Firestore-backed repository.
  - **Seasonal templates for challenges:** Implemented remote management of templates via Firebase Remote Config.

- **Next Steps:**
  - **Prepare release operations:** Code signing, flavor builds, and expanded CI.
  - **Develop competitive features:** Guided sessions, AI recommendations, and home screen widgets.
  - **Enhance Community Challenges:** Implement full user profile integration (beyond `ownerId` stubs) and premium rewards.
  - **Policy Documentation:** Create documentation for sleep sound analysis privacy and data handling.

## Contributing
- Keep this `README.md` up to date when adding services or workflows.
- Follow existing Riverpod patterns (AsyncNotifier) and ensure new
  features expose providers for testability.
- Run `tool/flutterw analyze`, `tool/flutterw test`, and platform build checks in CI before
  merging feature branches.

백업 네이티브 시험 실행기 `tool/backup_handoff_qa_app.dart`와 `LIFEAPP_HANDOFF_QA=true`는 전용 가상기기 합성 파일 검사에만 사용합니다. 일반 관찰 앱은 `lib/main.dart`로 빌드하며 최신 경로는 [관찰 실행 카드](docs/strategy/2026-09_lifebuddy_first_observation_runbook.md)를 따릅니다.
