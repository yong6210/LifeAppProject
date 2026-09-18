# Community Challenges Expansion

This document scopes the next iteration of Community Challenges:
user profiles + routine-first rewards.

## Status Snapshot (Updated 2026-03-07)
- Reward policy track (`1~5`) is complete.
  Reference: `docs/review/2026-03-04_community_rewards_checklist.md`
- Server-side reward validation track (`1~7`) is complete.
  Reference: `docs/review/2026-03-04_server-reward-validation_checklist.md`
- Reward analytics track (`1~7`) is complete.
  Reference: `docs/review/2026-03-04_reward-analytics_checklist.md`
- Member sub-collection migration track (phase 1) is complete:
  Cloud Function sync + repository read hydration + rules/index updates.
  Reference: `docs/review/2026-03-07_member-subcollection-migration_checklist.md`
- Legacy `members` array removal track (`1~7`) is complete.
  Reference: `docs/review/2026-03-07_legacy-members-array-removal_checklist.md`
- Legacy warning-observation track (`1~2`) is complete.
  Reference: `docs/review/2026-03-07_legacy-warning-observation_checklist.md`
- Reward remote rollout guardrails track (`1~7`) is complete.
  Reference: `docs/review/2026-03-07_reward-rollout-guardrails_checklist.md`
- Reward analytics remote-path integration-test track (`1~7`) is complete.
  Reference: `docs/review/2026-03-07_reward-analytics-remote-integration_checklist.md`
- Community member data contract is now standardized on
  `memberIds` + members sub-collection, and legacy root `members`
  dependency has been removed from production paths.

## Profile Integration
Goal: replace `ownerId` stubs and member display names with real user profiles.

Proposed data model:
- `users/{uid}`: `displayName`, `avatarUrl`, `timezone`, `premiumTier`
- `challenges/{id}/members/{uid}`: `joinedAt`, `focusMinutes`, `restMinutes`
- `challenges/{id}` summary: `ownerId`, `memberIds`, `privacy`, `template`

Checklist:
- [x] Create a `UserProfile` model and repository
- [x] Update `ChallengeMember` to include `avatarUrl` and `premiumTier`
- [x] Migrate Firestore writes to store member data in sub-collection
- [x] Update challenge list UI to read profile snapshots
- [x] Add security rules for read/write access
- [x] Add indexing for `memberIds` + `ownerId` queries

## Reward Policy
Goal: keep rewards motivational but not excessive, aligned to a routine app.

Reward concepts:
- Premium badge on challenge leaderboard
- Bonus streak multiplier (visual-only at first)
- Community-only routine boost pass (does not unlock app Premium)
- Focus sound pack unlock with coins

Checklist:
- [x] Define reward rules (lightweight progression: daily +15 coins, boost pass every 45 days)
- [x] Update `CommunityChallenge` UI to show rewards
- [x] Integrate with `RevenueCatService` as app premium entitlement source-of-truth
- [x] Migrate legacy local reward key (`reward_premium_until`) to routine boost key
- [x] Add regression tests for reward progression and legacy-key migration
- [x] Update localized copy to clarify "community rewards != app Premium"
- [x] Add server-side validation implementation (Cloud Function + Rules)
- [x] Add reward analytics events (daily claim/redeem success & failure)
- [x] Add reward remote rollout guardrails (feature flag + fallback window)

Current rules:
- Daily quest reward: +15 coins
- Routine boost pass: +1 every 45 completed days
- Routine boost activation: 7 days per pass
- App Premium entitlement: subscription state only (`RevenueCatService`)

Recent verification:
- `dart analyze` passed for reward/engagement/community reward files
- `flutter test test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart` passed
- `npm --prefix firebase/functions test -- --runInBand --testPathPattern='(life_buddy_state|community_rewards)\\.test\\.ts$'` passed
- `firebase emulators:exec --project demo-life-app-rules --only firestore "npm --prefix firebase/functions test -- --runInBand --testPathPattern='firestore_community_rewards\\.rules\\.test\\.ts$'"` passed
- `flutter test test/services/analytics/community_reward_analytics_test.dart test/services/engagement/engagement_store_test.dart` passed
- `flutter analyze lib/services/analytics/community_reward_analytics.dart lib/services/engagement/engagement_store.dart test/services/analytics/community_reward_analytics_test.dart test/services/engagement/engagement_store_test.dart` passed
- `flutter analyze lib/providers/remote_config_providers.dart lib/services/engagement/engagement_store.dart lib/services/engagement/reward_store.dart test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart test/services/engagement/reward_rollout_guardrails_test.dart test/services/analytics/community_reward_analytics_test.dart` passed
- `flutter test test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart test/services/engagement/reward_rollout_guardrails_test.dart test/services/analytics/community_reward_analytics_test.dart` passed
- `flutter analyze lib/services/analytics/community_reward_analytics.dart lib/services/engagement/engagement_store.dart test/services/engagement/support/remote_analytics_test_fixture.dart test/services/engagement/engagement_store_remote_analytics_test.dart test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart test/services/analytics/community_reward_analytics_test.dart` passed
- `flutter test test/services/engagement/engagement_store_remote_analytics_test.dart test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart test/services/analytics/community_reward_analytics_test.dart` passed
- Community regression tests passed:
  `test/features/community/community_challenge_model_test.dart`
  `test/features/community/community_repository_test.dart`
  `test/providers/community_challenges_provider_test.dart`

## Next Priority
1. Release readiness 잔여 항목 수행:
   `docs/release_readiness.md` 13번(backup health workflow vars/secrets + manual run) 차단 해소.
2. `gh` 인증/권한 확보 후 repo 변수/시크릿 주입 및
   `backup-provider-config-health.yml` 수동 1회 artifact 검증.
3. 이후 schedule 1회 성공까지 확인해 release gate를 닫는다.

## Server Validation Docs (2026-03-04)
- Context: `docs/review/2026-03-04_server-reward-validation_context.md`
- Plan: `docs/review/2026-03-04_server-reward-validation_plan.md`
- Checklist: `docs/review/2026-03-04_server-reward-validation_checklist.md`
- Update Log: `docs/review/2026-03-04_server-reward-validation_update_log.md`

## Reward Analytics Docs (2026-03-04)
- Context: `docs/review/2026-03-04_reward-analytics_context.md`
- Plan: `docs/review/2026-03-04_reward-analytics_plan.md`
- Checklist: `docs/review/2026-03-04_reward-analytics_checklist.md`
- Update Log: `docs/review/2026-03-04_reward-analytics_update_log.md`

## Reward Rollout Guardrails Docs (2026-03-07)
- Context: `docs/review/2026-03-07_reward-rollout-guardrails_context.md`
- Plan: `docs/review/2026-03-07_reward-rollout-guardrails_plan.md`
- Checklist: `docs/review/2026-03-07_reward-rollout-guardrails_checklist.md`
- Update Log: `docs/review/2026-03-07_reward-rollout-guardrails_update_log.md`

## Reward Analytics Remote Integration Docs (2026-03-07)
- Context: `docs/review/2026-03-07_reward-analytics-remote-integration_context.md`
- Plan: `docs/review/2026-03-07_reward-analytics-remote-integration_plan.md`
- Checklist: `docs/review/2026-03-07_reward-analytics-remote-integration_checklist.md`
- Update Log: `docs/review/2026-03-07_reward-analytics-remote-integration_update_log.md`

## Migration Notes
- Client model/repository no longer read or write legacy root `members`.
- Firestore Rules no longer require legacy `members` shape.
- `onCommunityChallengeWrite` no longer performs legacy-array-based live sync;
  it only clears subcollection on challenge delete and logs warning if legacy array is detected.
- Backfill/monitor scripts remain as migration/ops recovery tooling.
- Monitoring snapshot (March 7, 2026):
  - `firebase functions:list --project life-app-dev`:
    `onCommunityChallengeWrite` listed
  - `firebase functions:list --project life-app-ed218`:
    `onCommunityChallengeWrite` listed
  - `firebase functions:list --project life-app-prod-8b6e4`:
    `onCommunityChallengeWrite` listed
  - Firestore probe (`codex_probe_legacy_members_*`) write/delete:
    dev/staging/prod 모두 `HTTP 200`, warning log 관측 확인
  - Warning baseline query (`timestamp >= 2026-03-07T05:00:00Z`,
    `NOT jsonPayload.challengeId:\"codex_probe_\"`):
    dev/staging/prod 모두 `Legacy challenge members array detected` 0건
  - migration-only backfill 문서는 archived(reference-only) 상태로 전환
