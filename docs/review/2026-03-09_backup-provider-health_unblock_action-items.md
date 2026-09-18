# Backup Health Unblock Action Items

- Source Summary: `docs/review/2026-03-09_backup-provider-health_preflight_summary.json`
- Generated At (UTC): `2026-03-08T16:14:53Z`
- Overall Status: `blocked`
- Repo: `yong6210/LifeAppProject`
- Target Project: `life-app-prod-8b6e4`

## 현재 차단 신호

- `github_auth_status=authenticated`
- `oauth_has_analytics_readonly=true`
- `oauth_has_analytics_edit=false`
- `ga4_bigquery_links_status=ok`
- `bq_region_metadata_probe_status=ok`
- `bq_transfer_config_probe_status=empty`
- `cross_matched_projects=0`

## 빠른 재실행 (권장)

```bash
bash tool/ops/run_backup_health_unblock_iteration.sh \
  --repo yong6210/LifeAppProject \
  --target-project life-app-prod-8b6e4 \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations asia-northeast3,US,asia-northeast1,EU \
  --date-tag $(date +%F) \
  --attempt-manual-gate-if-ready true
```

## Blockers

- `bq_source_unresolved`

## 우선순위 실행 항목

### 1) GA4 -> BigQuery export dataset/location 확정

```bash
tool/ops/diagnose_backup_health_environment.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations asia-northeast3,US,asia-northeast1,EU \
  --target-project life-app-prod-8b6e4 \
  --markdown docs/review/$(date +%F)_backup-provider-health_env-diagnosis.md \
  --json docs/review/$(date +%F)_backup-provider-health_env-diagnosis.json

tool/ops/discover_backup_health_bq_cross_project.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations asia-northeast3,US,asia-northeast1,EU \
  --json docs/review/$(date +%F)_backup-provider-health_bq-cross-discovery.json
```

### 2) preflight 재실행

```bash
tool/ops/run_backup_health_unblock_preflight.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations asia-northeast3,US,asia-northeast1,EU \
  --target-project life-app-prod-8b6e4 \
  --prefix docs/review/2026-03-09_backup-provider-health_preflight
```

## manual gate 실행 (preflight 통과 후)

```bash
tool/ops/run_backup_health_workflow_manual_gate.sh \
  --repo yong6210/LifeAppProject \
  --project life-app-prod-8b6e4 \
  --dry-run true \
  --auto-discover true \
  --wait
```

## repo 상태 스냅샷 증적 저장 (manual gate 전/후)

```bash
tool/ops/capture_backup_health_repo_state.sh \
  --repo yong6210/LifeAppProject \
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
