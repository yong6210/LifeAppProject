# Project TODO

Current work (2026-09-18) is tracked in the [all-day product plan](docs/product_features.md) and [A01–A14 delivery backlog](docs/strategy/2026-09_lifebuddy_delivery_plan.md).

Completed repair bundles: [SDK/test/mobile-build baseline](docs/review/2026-09-18_build_repair.md), [timer recording/buddy storage](docs/review/2026-09-18_timer_recording_and_buddy_storage.md), [session retry/midnight accounting](docs/review/2026-09-18_session_dedup_and_midnight.md), and [notification delivery/failure states](docs/review/2026-09-18_alarm_delivery_and_failure_states.md). The N1 study selection/reuse flow is now implemented for internal evaluation; customer validation is still pending. The previous focus-only proposal and its effort estimate were not adopted.

Current product sequence follows [risk response and the next product stage](docs/strategy/2026-09_lifebuddy_next_stage.md): N1 local conditions/candidates/recent routine (implemented for internal study-flow evaluation; no user validation yet), N2 execution finish/reuse/companion reaction (N2a/b partial and natural focus results with neutral companion replies implemented; whole-routine summaries pending), N3 comparison observation, N4 repeat-use decision. This supersedes the earlier instruction to implement a full wake-up alarm next. Standalone alarms, nutrition/photos, and real routes remain in the all-day backlog with their own release gates. Product demand and competitive advantage remain unvalidated; prior technical repairs do not complete A01/A05/A16.

Current N3d preparation: [first-observation runbook](docs/strategy/2026-09_lifebuddy_first_observation_runbook.md) aligns the live-app introduction, controlled A/B setup, measurement endpoints, physical-device checklist, and an Android binary manifest. No new product code or customer evidence. Next: confirm available phones, run the scoped physical-device checks, and gather actual H1/H2 responses; do not keep expanding features or treating document revisions as validation.

Current N3c work: [truthful home and safe entry](docs/review/2026-09-19_home_entry_n3c.md) unifies study preparation entries, removes invented daily targets, distinguishes missing records, and protects running/paused/restored timers from navigation. Physical devices and customer validation remain pending.

Current N3b work: [full-app entry and native execution](docs/review/2026-09-19_full_app_entry_n3b.md) extends main/onboarding/home checks and repairs entry/native crashes. Physical-device lifecycle and user evidence remain pending.

Current N3a implementation: [observation entry and virtual-device checks](docs/review/2026-09-19_study_observation_n3a.md). The study path now uses a small execution screen with the existing engine, safe return, optional-rest finish, and recovery access. Physical-device delivery/lifecycle checks and actual user observations remain pending.

Current N2b implementation: [natural focus results](docs/review/2026-09-19_natural_focus_result_n2b.md) adds optional editable reports on existing records, task persistence, neutral companion replies, and retry for failed natural completion saves. Next: N3 observation entry and device verification.

Current N2a implementation: [partial focus finish](docs/review/2026-09-18_focus_finish_n2a.md) separates elapsed timer seconds from optional progress reports and preserves pending writes for retry. Device/user validation remains pending.

Current semantic repairs: neutral companion without activity scoring; sound-only recording results; sleep timer minutes separated from actual sleep on the primary home; explicit optional recording rather than automatic capture. See the next-stage document for remaining scope and verification.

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
