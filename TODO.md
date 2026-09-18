# Project TODO

Current work (2026-09-18) is tracked in the [all-day product plan](docs/product_features.md) and [A01–A14 delivery backlog](docs/strategy/2026-09_lifebuddy_delivery_plan.md).

Completed repair bundles: [SDK/test/mobile-build baseline](docs/review/2026-09-18_build_repair.md), [timer recording/buddy storage](docs/review/2026-09-18_timer_recording_and_buddy_storage.md), and [session retry/midnight accounting](docs/review/2026-09-18_session_dedup_and_midnight.md). New product features have not been implemented in this replanning task. The previous focus-only proposal and its effort estimate were not adopted.

Next inspect wake-up alarm implementation and failure paths (A02), then verify on physical devices. Nutrition/photo data and real route coverage follow (A03). Session recovery still needs device kill/storage-error/timezone checks; see the latest repair report. Character reward wiring remains unfinished. Completion of these repair bundles does not mean A01, A05 or A16 is fully complete.

The checklist below is retained as historical context. Its checked boxes do not certify the current working tree; current observed failures are recorded in the [assessment](docs/review/2026-09-18_project_assessment_and_planning.md).

## Release Readiness
- [x] Set up code signing for macOS and iOS builds
- [x] Define flavor builds (dev/staging/prod) and verify configuration
- [x] Expand CI to run `flutter analyze`, `flutter test`, and platform builds

## Product Features
- [ ] Guided sessions experience
- [ ] AI recommendations (scope and data pipeline)
- [ ] Home screen widgets (behavior, data, and refresh policy)

## Community Challenges
- [ ] User profile integration (beyond `ownerId` stubs)
- [ ] Premium rewards for challenges

## Privacy & Policy
- [x] Document sleep sound analysis data handling and privacy policy

## Design Review
- [x] UI review notes captured for all screens

## Design Follow-ups
- [x] Align typography, card elevation, and icon style across Home/Timer/Workout/Sleep tabs
- [x] Define a default background treatment and reserve gradients for hero surfaces
- [x] Standardize primary CTA placement per screen (top-right, bottom CTA, or FAB)
- [x] Localize remaining hard-coded strings (ensure consistent casing)
- [x] Add a clearer “Next action” tile on Home and a stronger anchor for the current workout step

## Build/Run Health
- [x] Ensure macOS Firebase options are configured (FlutterFire for macOS)
- [x] Re-run macOS app launch after Firebase configuration

## Verification Checklist (when shipping)
- [x] `flutter analyze`
- [x] `flutter test`
- [x] `flutter run -d macos`
