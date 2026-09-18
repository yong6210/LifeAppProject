# Backup Provider Options 운영 반영 템플릿 (2026-03-07)

Status: Template (Fill Required)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/review/2026-03-07_backup-provider-options_dashboard-runbook.md`
- `docs/review/2026-03-07_backup-provider-options_observability.md`
- `docs/release_readiness.md`
- `docs/review/2026-03-07_backup-provider-options_ga4-export-verification-checklist.md`
- `docs/review/2026-03-07_backup-provider-options_release-gate_snapshot-validation-summary.md`
- `docs/review/2026-03-07_backup-provider-options_remote-config-snapshot-report.md` (historical)
- `docs/review/2026-03-07_backup-provider-options_rollback-template.json`
- `tool/ops/discover_backup_health_bq_source.sh`
- `tool/ops/discover_backup_health_bq_cross_project.sh`
- `tool/ops/diagnose_backup_health_environment.sh`
- `tool/ops/bootstrap_backup_health_repo_config.sh`
- `tool/ops/validate_backup_provider_options_contract.sh`
- `tool/ops/fetch_backup_provider_options_snapshot.sh`
- `tool/ops/run_backup_provider_snapshot_validation_matrix.sh`
- `tool/ops/apply_backup_provider_options_remote_config.sh`

## 1) 운영 바인딩 시트 (실값 입력)

| 항목 | 값(실환경 입력) |
|---|---|
| Project ID | `life-app-prod-8b6e4` |
| BigQuery Dataset | `analytics_life_app_prod_8b6e4` (candidate, verify actual export dataset) |
| Looker Dashboard URL | `<dashboard-url>` |
| GA4 Exploration URL | `<exploration-url>` |
| Scheduled Query Name | `<scheduled-query-name>` |
| Scheduled Query Frequency | `<e.g. every 5 minutes>` |
| GitHub Workflow Run URL | `<actions-run-url>` |
| Warning Channel | `<e.g. #lifeapp-ops>` |
| Critical Channel | `<e.g. #lifeapp-incidents>` |
| Paging Service | `<e.g. lifeapp-core>` |
| Primary Owner | `<name/role>` |
| Secondary Owner | `<name/role>` |
| Release Approver | `<name/role>` |

### GitHub Actions Repository Variables / Secrets

| 구분 | 키 | 값(실환경 입력) |
|---|---|---|
| Variable | `BACKUP_HEALTH_GCP_PROJECT` | `life-app-prod-8b6e4` |
| Variable | `BACKUP_HEALTH_BQ_DATASET` | `analytics_life_app_prod_8b6e4` (candidate) |
| Variable | `BACKUP_HEALTH_BQ_LOCATION` | `<US or asia-northeast3(optional)>` |
| Variable | `BACKUP_HEALTH_DRY_RUN` | `<true|false>` |
| Secret | `GCP_SERVICE_ACCOUNT_KEY` | `<configured: yes/no>` |
| Secret | `BACKUP_HEALTH_SLACK_WEBHOOK_URL` | `<configured: yes/no>` |

## 2) 배포 전 체크

- [ ] `backup_provider_config_resolved` 이벤트 유입 확인
- [ ] BigQuery 집계 SQL 스케줄링 완료
- [ ] `tool/ops/apply_backup_provider_options_remote_config.sh --project ... --mode payload --payload-file ... --response-json ...` 적용/응답 확인
- [ ] `tool/ops/fetch_backup_provider_options_snapshot.sh --project life-app-prod-8b6e4 --output ... --validator-input ...` 실행 후 `read_status` 확인
- [ ] `tool/ops/run_backup_provider_snapshot_validation_matrix.sh --prefix <date>_backup-provider-options` 실행 후 summary 산출
- [ ] `tool/ops/validate_backup_provider_options_contract.sh --payload-file docs/review/2026-03-07_backup-provider-options_staging-template.json --mode payload --json ... --markdown ...` 실행 통과
- [ ] `tool/ops/validate_backup_provider_options_contract.sh --payload-file docs/review/2026-03-07_backup-provider-options_rollback-template.json --mode rollback --json ... --markdown ...` 실행 통과
- [ ] `tool/ops/discover_backup_health_bq_source.sh --project ... --locations ... --json ...` 실행 후 dataset/location 확정
- [ ] (필요 시) `tool/ops/discover_backup_health_bq_cross_project.sh --projects ... --locations ... --json ...` 실행 후 교차 프로젝트 확인
- [ ] `tool/ops/diagnose_backup_health_environment.sh --projects ... --locations ... --markdown ... --json ...` 실행 후 환경 블로커 확인
- [ ] (선택) `tool/ops/bootstrap_backup_health_repo_config.sh --project ... --auto-discover ...`로 변수값 자동 설정 검증
- [ ] `tool/ops/check_backup_provider_config_health.sh --dry-run --markdown ... --json ...` 실행 결과 확인
- [ ] `tool/ops/bootstrap_backup_health_repo_config.sh --print-only ...` 출력 검토
- [ ] Repository Variables/Secrets 실값 주입 완료
- [ ] `.github/workflows/backup-provider-config-health.yml` 수동 실행 성공
- [ ] schedule 실행 1회 성공 확인
- [ ] Looker/GA4 대시보드 링크 공유 완료
- [ ] Warning 테스트 알림 수신 확인(스크린샷/링크 첨부)
- [ ] Critical 테스트 알림 수신 확인(스크린샷/링크 첨부)
- [ ] Primary/Secondary 오너 ACK 확인
- [ ] 롤백 절차(`backup_provider_options = null`) 리허설 완료

## 3) 테스트 알림 증적

| 구분 | 증적 링크 |
|---|---|
| Environment diagnosis markdown output | `<link>` |
| Environment diagnosis JSON output | `<link>` |
| Remote config apply response JSON | `<link>` |
| Remote config apply print-only request (prod) | `<link>` |
| Remote config snapshot JSON output (prod) | `<link>` |
| Remote config validator input JSON (prod) | `<link>` |
| Snapshot validation summary JSON | `<link>` |
| Snapshot validation summary Markdown | `<link>` |
| Contract validation markdown output (payload) | `<link>` |
| Contract validation JSON output (payload) | `<link>` |
| Contract validation markdown output (rollback) | `<link>` |
| Contract validation JSON output (rollback) | `<link>` |
| BQ source discovery JSON output | `<link>` |
| BQ cross-project discovery JSON output | `<link>` |
| Health check dry-run output | `<link>` |
| Health check JSON output | `<link>` |
| Warning test alert | `<link>` |
| Critical test alert | `<link>` |
| Incident channel message permalink | `<link>` |

## 4) 승인 로그

| 시각 (UTC) | 승인자 | 메모 |
|---|---|---|
| `<YYYY-MM-DD HH:mm>` | `<name>` | `<approved/review required>` |

## 5) 후속 메모

- `<post-release observation note>`
