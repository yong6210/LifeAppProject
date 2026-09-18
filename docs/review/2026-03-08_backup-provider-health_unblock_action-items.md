# Backup Health Unblock Action Items

- Source Summary: `docs/review/2026-03-08_backup-provider-health_preflight_summary.json`
- Generated At (UTC): `2026-03-08T15:12:29Z`
- Overall Status: `blocked`
- Repo: `yong6210/Flutter_Project_1`
- Target Project: `life-app-prod-8b6e4`

## 현재 차단 신호

- `github_auth_status=authenticated`
- `oauth_has_analytics_readonly=true`
- `oauth_has_analytics_edit=false`
- `ga4_bigquery_links_status=not_linked_or_unavailable`
- `bq_region_metadata_probe_status=permission_denied`
- `bq_transfer_config_probe_status=empty`
- `cross_matched_projects=0`

## 빠른 재실행 (권장)

```bash
bash tool/ops/run_backup_health_unblock_iteration.sh \
  --repo yong6210/Flutter_Project_1 \
  --target-project life-app-prod-8b6e4 \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --date-tag $(date +%F) \
  --attempt-manual-gate-if-ready true
```

## Blockers

- `bq_region_metadata_permission_denied`
- `bq_transfer_configs_not_found`
- `bq_source_unresolved`

## 우선순위 실행 항목

### 1) BigQuery metadata 조회 권한 확인/보강

```bash
ACTIVE_ACCOUNT="$(gcloud auth list --filter=status:ACTIVE --format='value(account)' | head -n 1)"
echo "Active account: ${ACTIVE_ACCOUNT}"
bq query --project_id="life-app-prod-8b6e4" --location=US --use_legacy_sql=false \
  'SELECT table_schema FROM `region-us`.INFORMATION_SCHEMA.TABLES LIMIT 1'
```
- 최소 확인 권한:
  - `roles/bigquery.jobUser` (project)
  - `roles/bigquery.dataViewer` (export dataset)
  - region metadata 조회 가능 권한

### 2) GA4 -> BigQuery export dataset/location 확정

```bash
tool/ops/diagnose_backup_health_environment.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --target-project life-app-prod-8b6e4 \
  --markdown docs/review/$(date +%F)_backup-provider-health_env-diagnosis.md \
  --json docs/review/$(date +%F)_backup-provider-health_env-diagnosis.json

tool/ops/discover_backup_health_bq_cross_project.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --json docs/review/$(date +%F)_backup-provider-health_bq-cross-discovery.json
```

### 3) preflight 재실행

```bash
tool/ops/run_backup_health_unblock_preflight.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --target-project life-app-prod-8b6e4 \
  --prefix docs/review/2026-03-08_backup-provider-health_preflight
```

## manual gate 실행 (preflight 통과 후)

```bash
tool/ops/run_backup_health_workflow_manual_gate.sh \
  --repo yong6210/Flutter_Project_1 \
  --project life-app-prod-8b6e4 \
  --dry-run true \
  --auto-discover true \
  --wait
```

## repo 상태 스냅샷 증적 저장 (manual gate 전/후)

```bash
tool/ops/capture_backup_health_repo_state.sh \
  --repo yong6210/Flutter_Project_1 \
  --workflow backup-provider-config-health.yml \
  --json docs/review/$(date +%F)_backup-provider-health_repo-state-snapshot.json \
  --markdown docs/review/$(date +%F)_backup-provider-health_repo-state-snapshot.md
```

## 완료 판정

- preflight summary에서 아래 모두 충족:
  - `github_auth_status`가 `authenticated` 또는 `token_env_present`
  - `oauth_has_analytics_readonly=true` 또는 `oauth_has_analytics_edit=true`
  - `cross_matched_projects > 0` 또는 `confirmed_dataset/location` 입력
- `run_backup_health_workflow_manual_gate.sh`로 `workflow_dispatch` run id 확보 및 성공 확인
- repo state snapshot에서 필수 변수/시크릿 존재와 최근 run 성공 이력 확인
