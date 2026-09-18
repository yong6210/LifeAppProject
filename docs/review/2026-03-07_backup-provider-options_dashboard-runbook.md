# Backup Provider Options 대시보드/알람 런북 (2026-03-07)

Status: Ready
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/review/2026-03-07_backup-provider-options_observability.md`
- `docs/review/2026-03-07_backup-provider-options_bigquery-metrics.sql`
- `docs/review/2026-03-07_backup-provider-options_ops-handoff-template.md`
- `docs/review/2026-03-07_backup-provider-options_ga4-export-verification-checklist.md`
- `docs/review/2026-03-07_backup-provider-options_release-gate_snapshot-validation-summary.md`
- `docs/review/2026-03-07_backup-provider-options_remote-config-snapshot-report.md` (historical)
- `docs/release_readiness.md`
- `tool/ops/check_backup_provider_config_health.sh`
- `tool/ops/validate_backup_provider_options_contract.sh`
- `tool/ops/fetch_backup_provider_options_snapshot.sh`
- `tool/ops/run_backup_provider_snapshot_validation_matrix.sh`
- `tool/ops/apply_backup_provider_options_remote_config.sh`
- `tool/ops/discover_backup_health_bq_source.sh`
- `tool/ops/discover_backup_health_bq_cross_project.sh`
- `tool/ops/discover_backup_health_bq_by_enumeration.sh`
- `tool/ops/diagnose_backup_health_environment.sh`
- `tool/ops/bootstrap_backup_health_repo_config.sh`
- `.github/workflows/backup-provider-config-health.yml`

## 목적

- `backup_provider_config_resolved` 이벤트를 운영 대시보드에서 상시 관측한다.
- 임계치 초과 시 알람 오너/채널/에스컬레이션 흐름을 고정한다.

## 운영 도구 기준 (v1)

1. 실시간 확인: GA4 Explorations
2. 집계 SoT: BigQuery (GA4 export)
3. 운영 대시보드: Looker Studio (BigQuery source)
4. 알람: GitHub Actions health-check(권장) 또는 Cloud Scheduler + BigQuery query + Slack Webhook

## GitHub Actions 자동 실행 (권장)

워크플로우:
- `.github/workflows/backup-provider-config-health.yml`

트리거:
- `schedule`: 매시 5분
- `workflow_dispatch`: 수동 실행(프로젝트/데이터셋/위치/드라이런 입력 가능)

필수 Repository Variables:
- `BACKUP_HEALTH_GCP_PROJECT`
- `BACKUP_HEALTH_BQ_DATASET` (선택, 미설정 시 `analytics_<project>` 사용)
- `BACKUP_HEALTH_BQ_LOCATION` (선택, 예: `US`, `asia-northeast3`)
- `BACKUP_HEALTH_DRY_RUN` (`true|false`, 기본 권장: `false`)

권장:
- 실제 GA4 export dataset 이름이 기본 규칙(`analytics_<project>`)과 다를 수 있으므로 `BACKUP_HEALTH_BQ_DATASET`을 명시 설정한다.

dataset/location 탐색:
```bash
tool/ops/discover_backup_health_bq_source.sh \
  --project life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --json docs/review/<date>_backup-health-bq-discovery.json
```

교차 프로젝트 탐색(단일 프로젝트 미탐색 시):
```bash
tool/ops/discover_backup_health_bq_cross_project.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --json docs/review/<date>_backup-health-cross-project-discovery.json
```

환경 진단(권한/스코프/탐색 결과 일괄 수집):
```bash
tool/ops/diagnose_backup_health_environment.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --markdown docs/review/<date>_backup-health-env-diagnosis.md \
  --json docs/review/<date>_backup-health-env-diagnosis.json
```

필수 Repository Secrets:
- `GCP_SERVICE_ACCOUNT_KEY`
- `BACKUP_HEALTH_SLACK_WEBHOOK_URL` (dry-run 전용이면 생략 가능)

부트스트랩(gh CLI):
```bash
tool/ops/bootstrap_backup_health_repo_config.sh \
  --project life-app-prod-8b6e4 \
  --dataset <actual-ga4-export-dataset> \
  --location <bq-location> \
  --repo <owner/repo> \
  --dry-run false
```

자동 탐색 기반 부트스트랩:
```bash
tool/ops/bootstrap_backup_health_repo_config.sh \
  --project life-app-prod-8b6e4 \
  --auto-discover \
  --discover-locations US,asia-northeast3 \
  --repo <owner/repo> \
  --dry-run false
```

GCP Service Account 최소 권한:
- BigQuery Job User (`roles/bigquery.jobUser`) at project level
- BigQuery Data Viewer (`roles/bigquery.dataViewer`) for GA4 export dataset

스크립트 종료 코드 규칙:
- `0`: 임계치 정상(`ok`/`info`)
- `1`: warning 임계치 초과
- `2`: critical 임계치 초과

## 1) GA4 Exploration 구성

대상 이벤트
- `backup_provider_config_resolved`

필수 차원
- `status`

필수 지표
- Event count

필터
- Last 24 hours

확인 포인트
- `status=invalid_json|invalid_shape|no_valid_rows` 비율 급증 여부
- `status=parsed_with_drops` 비율 추세

## 2) BigQuery 집계 테이블/뷰

템플릿 SQL:
- `docs/review/2026-03-07_backup-provider-options_bigquery-metrics.sql`

권장 배치
1. 5분 주기 scheduled query로 최근 24h 집계 산출
2. 결과를 `ops_metrics.backup_provider_config_metrics_latest`로 upsert

필수 컬럼
- `window_end_at`
- `total_events`
- `parse_success_rate`
- `default_fallback_rate`
- `hard_failure_rate`
- `row_drop_rate`
- `missing_rate`

운영 점검 스크립트(로컬/CI 공용):
```bash
tool/ops/check_backup_provider_config_health.sh \
  --project <gcp-project-id> \
  --dataset <ga4-export-dataset> \
  --location <bq-location> \
  --webhook-url <slack-incoming-webhook-url> \
  --markdown docs/review/<date>_backup-provider-health.md \
  --json docs/review/<date>_backup-provider-health.json
```

드라이런:
```bash
tool/ops/check_backup_provider_config_health.sh \
  --project <gcp-project-id> \
  --dataset <ga4-export-dataset> \
  --location <bq-location> \
  --dry-run
```

## 3) Looker Studio 대시보드 패널

대시보드 이름
- `LifeApp / Backup Provider Config Health`

패널 1: Parse Success Rate (24h)
- 표시: scorecard
- 경고선: `99.0%`

패널 2: Default Fallback Rate (24h)
- 표시: scorecard + trend
- 경고선: `1.0%`

패널 3: Hard Failure Rate (24h)
- 표시: scorecard
- 경고선: `0.3%`

패널 4: Status Distribution (24h)
- 표시: stacked bar
- breakdown: `status`

패널 5: Row Drop Rate (24h)
- 표시: scorecard + trend
- 경고선: `2.0%`

## 4) 알람 오너/채널

기본 오너(역할 기준)
- Primary: Backend On-call Engineer
- Secondary: Mobile On-call Engineer
- Approver: Product/Release Owner

기본 채널(팀 환경에 맞게 치환)
- Warning: `#lifeapp-ops`
- Critical: `#lifeapp-incidents`
- Paging: 온콜 도구의 `lifeapp-core` 서비스

## 5) 에스컬레이션 정책

Warning 트리거
- `default_fallback_rate >= 5%` (24h, events >= 100)
- 또는 `row_drop_rate >= 10%` (24h, events >= 100)

처리 SLA
1. T+15m: Primary 확인 및 원인 분류
2. T+30m: Secondary 합류, payload 교정안 확정
3. T+60m: 교정 payload 스테이징 검증 완료

Critical 트리거
- 30분 창에서 hard failure `>= 5건` AND hard failure rate `>= 20%` (events >= 25)

처리 SLA
1. T+10m: Primary ack + 즉시 롤백(`backup_provider_options=null`)
2. T+20m: Secondary/Approver 브릿지 호출
3. T+60m: incident note + 재발 방지 액션 등록

## 6) 운영 체크 절차

1. 알람 발생 시 최근 payload 변경 이력 확인
2. 스키마(`value`, `label_key`) 누락/오타/중복 value/비정규(canonical 아님) value 점검
3. `intl_en.arb`/`intl_ko.arb` 키 존재 확인
4. 필요 시 즉시 롤백 후 15분 재관측
5. 정상화 후 스테이징 재검증 -> 프로덕션 재적용

계약 자동 점검(권장):

```bash
tool/ops/validate_backup_provider_options_contract.sh \
  --payload-file docs/review/2026-03-07_backup-provider-options_staging-template.json \
  --mode payload \
  --json docs/review/<date>_backup-provider-options-contract.json \
  --markdown docs/review/<date>_backup-provider-options-contract.md
```

payload 적용(스테이징/프로덕션 전용, 주의):

```bash
tool/ops/apply_backup_provider_options_remote_config.sh \
  --project <gcp-project-id> \
  --mode payload \
  --payload-file docs/review/2026-03-07_backup-provider-options_staging-template.json \
  --response-json docs/review/<date>_backup-provider-options_apply.<project>.json
```

## 7) 완료 기준

- GA4 exploration 공유 링크 생성
- BigQuery scheduled query 배포
- Looker Studio 대시보드 링크 공유
- Warning/Critical 알람이 운영 채널로 수신됨을 테스트 메시지로 검증
- `ops-handoff-template` 실값 입력 및 승인 로그 완료

## 8) 트러블슈팅 (dataset/location 미식별)

증상:
- `tool/ops/bootstrap_backup_health_repo_config.sh`/`tool/ops/run_backup_health_workflow_manual_gate.sh`가
  `GitHub auth missing`으로 즉시 종료
- `tool/ops/discover_backup_health_bq_source.sh`가 `No matching dataset/location found` 반환
- `tool/ops/check_backup_provider_config_health.sh`가 dataset not found로 실패
- `tool/ops/discover_backup_health_bq_cross_project.sh`에서도 매칭 0건
- `tool/ops/discover_backup_health_bq_by_enumeration.sh`에서도 `events_*` 테이블 0건
- `tool/ops/diagnose_backup_health_environment.sh`에서 `analytics_admin_probe=error: Request had insufficient authentication scopes.` 반환
- `tool/ops/diagnose_backup_health_environment.sh`에서 `ga4_bigquery_links_probe=error: Request had insufficient authentication scopes.` 반환
- `tool/ops/diagnose_backup_health_environment.sh`에서 `bq_transfer_config_probe=empty` 반환
- `tool/ops/diagnose_backup_health_environment.sh`에서 `bq_region_metadata_probe=permission_denied` 반환
- `tool/ops/fetch_backup_provider_options_snapshot.sh`가 `403 PERMISSION_DENIED (SERVICE_DISABLED: firestore.googleapis.com)` 반환

확인:
1. GitHub 인증 확보:
   - `gh auth login` 또는
   - `GH_TOKEN`/`GITHUB_TOKEN` 환경 변수 주입(권장 scope: repo/workflow)
2. Firebase/GA4 -> BigQuery export가 대상 프로젝트(`life-app-prod-8b6e4`)에 실제 연결되어 있는지 확인
3. export dataset이 다른 project에 생성됐는지 확인(연결 프로젝트와 앱 프로젝트 불일치 케이스)
4. 실행 계정 권한 확인:
   - `roles/bigquery.jobUser`
   - `roles/bigquery.dataViewer`
   - (탐색용) dataset/table metadata 조회 권한
5. region 단위 스키마 조회 결과가 `[]`면(예: `region-us.INFORMATION_SCHEMA.SCHEMATA`) export 자체 미구성 또는 권한 부족 가능성이 높음
6. 후보명 기반 탐색으로 못 찾을 경우 dataset 전수 열거 기반으로 확인:
   - `tool/ops/discover_backup_health_bq_by_enumeration.sh --json docs/review/<date>_backup-provider-health_bq-enumeration-discovery.json`
7. Firebase 측 measurementId/projectNumber/analyticsPropertyId를 먼저 수집해 콘솔 대조 기준 확보:
   - `tool/ops/collect_firebase_measurement_ids.sh --json docs/review/<date>_backup-provider-health_measurement-ids.json --markdown docs/review/<date>_backup-provider-health_measurement-ids.md`
8. 수집 결과의 `dataset_candidates`(projectNumber + propertyId)를 강제 주입해 존재 여부 재검증:
   - `tool/ops/discover_backup_health_bq_cross_project.sh --projects ... --locations ... --datasets <analytics_dataset_candidates_csv> --json docs/review/<date>_backup-provider-health_bq-cross-discovery.dataset-candidates.json`
9. remote config 스냅샷 단계가 `SERVICE_DISABLED`로 차단되면:
   - `firestore.googleapis.com` 활성화 확인
   - 활성화 후 snapshot + contract validation 재실행
10. GA4 BigQueryLinks probe가 scope 부족이면:
   - 계정 토큰에 `analytics.readonly` 또는 `analytics.edit` scope가 포함되도록 재인증
   - 재실행 후 `ga4_bigquery_links_probe`에서 link count/project 확인
11. transfer-config probe가 `empty`이면:
   - GA4 export가 BigQuery Data Transfer 경로로 생성되지 않았거나 권한/리전 범위가 다른 경우이므로
     콘솔에서 실제 export destination project/location을 다시 확인
