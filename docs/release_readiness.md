# Release Readiness

This document consolidates the release checklist, flavor configuration, and CI
expectations for Life App.

## Checklist
- [x] Confirm bundle IDs and app names for dev/staging/prod across Android, iOS, and macOS
- [x] Wire iOS code signing for dev/staging/prod (certs, profiles, entitlements)
- [x] Wire macOS code signing for dev/staging/prod (certs, profiles, entitlements)
- [x] Confirm Android release keystore and update `android/key.properties`
- [x] Configure GitHub Actions CI for analyze/test + flavor builds
- [x] Verify flavor builds exist for Android, iOS, and macOS
- [ ] Configure backup-provider health workflow variables/secrets and verify one manual run
- [x] Validate `remote_config/app.backup_provider_options` payload and rollback path before prod release

Current blocker (2026-03-09):
- Backup-provider health workflow 13번 게이트는 아직 `blocked`.
  - 해소된 항목:
    - GitHub 인증 완료 (`gh auth status`: authenticated)
    - workflow 기본 브랜치 배포 완료 (PR #10 merge)
    - Step3 변수/시크릿 반영 완료
    - ADC quota project 설정 + `analyticsadmin.googleapis.com` 활성화 완료
    - auth prerequisite check `ready` 확인 (`2026-03-08T15:24:57Z` UTC)
    - GA4 BigQuery link 생성 확인
      (`project=345179516231`, `location=asia-northeast3`, `streamingExportEnabled=true`)
  - 현재 차단:
    - `bq_source_unresolved`
  - Step4 실행 상태:
    - manual dispatch/run 추적은 성공 (attempt8, run `22823825361`)
    - artifact 업로드도 확인(`backup-provider-health-22823825361`)
    - 현재는 BigQuery link는 생성됐지만 export dataset이 아직 BigQuery에서 보이지 않아
      run 결론이 `failure`이며 green run 조건 미충족
  - 최신 근거 문서:
    - `docs/review/2026-03-07_backup-provider-health-workflow_checklist.md`
    - `docs/review/2026-03-09_backup-provider-health_auth-prereq-check.md`
    - `docs/review/2026-03-09_backup-provider-health_ga4-bigquery-link-evidence.md`
    - `docs/review/2026-03-09_backup-provider-health_preflight_summary.md`
    - `docs/review/2026-03-09_backup-provider-health_unblock_action-items.md`
    - `docs/review/2026-03-09_backup-provider-health_unblock-iteration_summary.md`
    - `docs/review/2026-03-09_backup-provider-health_manual-gate.attempt8_manual-gate.log`
- Remote Config gate evidence (완료):
  - `docs/review/2026-03-07_backup-provider-options_release-gate_snapshot-validation-summary.md`
  - `docs/review/2026-03-07_backup-provider-options_release-gate_contract-validation.life-app-prod-8b6e4.md`
  - `docs/review/2026-03-07_backup-provider-options_remote-config-snapshot-report.md`

## Flavor Matrix
Android:
- `dev`: `com.ymcompany.lifeapp.dev`
- `staging`: `com.ymcompany.lifeapp.staging`
- `prod`: `com.ymcompany.lifeapp`

iOS:
- Schemes: `dev`, `staging`, `prod` (`ios/Runner.xcodeproj/xcshareddata/xcschemes/`)
- Configs: `Release-dev`, `Release-staging`, `Release-prod`

macOS:
- Config directories under `macos/Runner/Configs/` (`dev`, `staging`, `prod`)
- App info overrides in `AppInfo-<flavor>.xcconfig`

`FLAVOR` is injected via `--dart-define=FLAVOR=<flavor>` and used by
`lib/core/firebase/firebase_options_factory.dart` to select Firebase options.

## Build Commands
Android:
```sh
flutter build apk --flavor dev --dart-define=FLAVOR=dev
flutter build apk --flavor staging --dart-define=FLAVOR=staging
flutter build apk --flavor prod --dart-define=FLAVOR=prod
```

iOS (no codesign, simulator):
```sh
flutter build ios --simulator --no-codesign --flavor dev --dart-define=FLAVOR=dev
flutter build ios --simulator --no-codesign --flavor staging --dart-define=FLAVOR=staging
flutter build ios --simulator --no-codesign --flavor prod --dart-define=FLAVOR=prod
```

macOS:
```sh
flutter build macos --debug --flavor dev --dart-define=FLAVOR=dev
flutter build macos --debug --flavor staging --dart-define=FLAVOR=staging
flutter build macos --debug --flavor prod --dart-define=FLAVOR=prod
```

## Code Signing Notes
iOS:
- Verify bundle IDs + provisioning profiles per flavor.
- Set `DEVELOPMENT_TEAM` and `PRODUCT_BUNDLE_IDENTIFIER` in the flavor configs.
- Update entitlements in `ios/Runner/Runner.entitlements` if new capabilities
  are added (e.g., HealthKit, push notifications).
- Use `tool/ios/export_team_ids.sh` to audit scheme team IDs.

macOS:
- Confirm bundle IDs + provisioning profiles per flavor.
- Ensure the macOS entitlements match any required capabilities
  (`macos/Runner/DebugProfile.entitlements` and `macos/Runner/Release.entitlements`).

Android:
- Use `tool/ops/create_android_keystore.sh` to generate a release keystore.
- Store keystore credentials in `android/key.properties` or CI secrets.

## GitHub Actions CI
CI runs on macOS runners in `.github/workflows/ci.yml`:
- `flutter analyze`
- `flutter test`
- Android/iOS/macOS flavor builds per `dev`, `staging`, `prod`

If secrets are required (API keys, Firebase, RevenueCat), use
`tool/ci/generate_dart_define_file.dart` and supply the base64 payload via
`DART_DEFINE_<FLAVOR>` GitHub secrets.

Operational health-check workflow for backup-provider config:
- `.github/workflows/backup-provider-config-health.yml` (hourly + manual dispatch)
- Requires repo variables: `BACKUP_HEALTH_GCP_PROJECT`, `BACKUP_HEALTH_BQ_DATASET`(optional), `BACKUP_HEALTH_BQ_LOCATION`(optional), `BACKUP_HEALTH_DRY_RUN`
- Requires repo secrets: `GCP_SERVICE_ACCOUNT_KEY`, `BACKUP_HEALTH_SLACK_WEBHOOK_URL`(optional in dry-run only)
- Discovery helper script: `tool/ops/discover_backup_health_bq_source.sh`
- Cross-project discovery helper: `tool/ops/discover_backup_health_bq_cross_project.sh`
- Enumeration discovery helper: `tool/ops/discover_backup_health_bq_by_enumeration.sh`
- Environment diagnosis helper: `tool/ops/diagnose_backup_health_environment.sh`
- Unblock preflight helper: `tool/ops/run_backup_health_unblock_preflight.sh`
- Unblock iteration helper: `tool/ops/run_backup_health_unblock_iteration.sh`
- Setup helper script: `tool/ops/bootstrap_backup_health_repo_config.sh`
- Remote config contract validator: `tool/ops/validate_backup_provider_options_contract.sh`
- Remote config snapshot reader: `tool/ops/fetch_backup_provider_options_snapshot.sh`
- Remote config snapshot+contract matrix runner: `tool/ops/run_backup_provider_snapshot_validation_matrix.sh`
- Remote config apply helper: `tool/ops/apply_backup_provider_options_remote_config.sh`

## Remote Config Gate
- Before production release, verify the `backup_provider_options` schema and
  rollback steps documented in:
  `docs/review/2026-03-07_backup-provider-options_remote-config_contract.md`
- GA4 export verification checklist:
  `docs/review/2026-03-07_backup-provider-options_ga4-export-verification-checklist.md`
- Operational dashboard/alert runbook:
  `docs/review/2026-03-07_backup-provider-options_dashboard-runbook.md`
- Ops handoff fill sheet:
  `docs/review/2026-03-07_backup-provider-options_ops-handoff-template.md`
- Snapshot verification report (gate 기준):
  `docs/review/2026-03-07_backup-provider-options_release-gate_snapshot-validation-summary.md`
- Historical snapshot report (reference only):
  `docs/review/2026-03-07_backup-provider-options_remote-config-snapshot-report.md`
- Contract validation templates:
  `docs/review/2026-03-07_backup-provider-options_staging-template.json`,
  `docs/review/2026-03-07_backup-provider-options_rollback-template.json`
- Recommended preflight:
```sh
tool/ops/run_backup_provider_snapshot_validation_matrix.sh \
  --prefix <date>_backup-provider-options

tool/ops/apply_backup_provider_options_remote_config.sh \
  --project <gcp-project-id> \
  --mode payload \
  --payload-file docs/review/2026-03-07_backup-provider-options_staging-template.json \
  --response-json docs/review/<date>_backup-provider-options_apply.<project>.json

tool/ops/fetch_backup_provider_options_snapshot.sh \
  --project life-app-prod-8b6e4 \
  --output docs/review/<date>_backup-provider-options_snapshot.prod.json \
  --validator-input docs/review/<date>_backup-provider-options_validator-input.prod.json

tool/ops/validate_backup_provider_options_contract.sh \
  --payload-file docs/review/2026-03-07_backup-provider-options_staging-template.json \
  --mode payload

tool/ops/validate_backup_provider_options_contract.sh \
  --payload-file docs/review/2026-03-07_backup-provider-options_rollback-template.json \
  --mode rollback
```
- Minimum gate:
  1) Parse success in staging
  2) Label keys exist in both `intl_en.arb`/`intl_ko.arb`
  3) Key deletion (`null`) returns UI to defaults
  4) 24h 관측에서 `hard failure` 경고 조건 미충족 확인
     (`docs/review/2026-03-07_backup-provider-options_observability.md`)
  5) `.github/workflows/backup-provider-config-health.yml` 수동 1회 + schedule 1회 성공 및 artifact 확인
