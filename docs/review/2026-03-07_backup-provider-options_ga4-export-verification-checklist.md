# Backup Provider Options GA4 Export 점검 체크리스트 (2026-03-07)

Status: Active
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/review/2026-03-07_backup-provider-options_dashboard-runbook.md`
- `docs/review/2026-03-07_backup-provider-options_ops-handoff-template.md`
- `tool/ops/discover_backup_health_bq_source.sh`
- `tool/ops/discover_backup_health_bq_cross_project.sh`
- `tool/ops/diagnose_backup_health_environment.sh`
- `tool/ops/check_backup_provider_config_health.sh`

## 목적

- `backup_provider_config_resolved` 관측을 위해 GA4 -> BigQuery export 경로가 실제로 활성 상태인지 확인한다.
- dataset/location을 확정하고 workflow 변수값(`BACKUP_HEALTH_BQ_DATASET`, `BACKUP_HEALTH_BQ_LOCATION`)을 고정한다.

## 0) 사전 확인

- 앱 프로젝트 식별자:
  - dev: `life-app-dev`
  - staging: `life-app-ed218`
  - prod: `life-app-prod-8b6e4`
- 현재 CLI 계정에 BigQuery metadata 조회 권한이 있는지 확인:
```bash
gcloud auth list
bq ls --project_id life-app-prod-8b6e4
```

## 1) 콘솔에서 export 연결 확인

1. Firebase Console -> 해당 프로젝트 -> Project settings -> Integrations
2. Google Analytics 링크 상태 확인(링크 누락 시 우선 연결)
3. GA4(Admin) -> BigQuery Links에서 export 링크 확인
4. 대상 프로젝트/리전/데이터셋 이름 기록

필수 기록값:
- Export Project ID
- Export Dataset ID
- Export Location
- Streaming export 사용 여부

## 2) CLI로 dataset/location 검증

단일 프로젝트 탐색:
```bash
tool/ops/discover_backup_health_bq_source.sh \
  --project life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --json docs/review/<date>_backup-health-bq-discovery.json
```

교차 프로젝트 탐색(필요 시):
```bash
tool/ops/discover_backup_health_bq_cross_project.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --json docs/review/<date>_backup-health-cross-project-discovery.json
```

환경 진단(권한/스코프 포함):
```bash
tool/ops/diagnose_backup_health_environment.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --markdown docs/review/<date>_backup-health-env-diagnosis.md \
  --json docs/review/<date>_backup-health-env-diagnosis.json
```

판정:
- `status=match`가 1건이면 해당 `dataset/location`을 채택
- 매칭 0건이면 export 미구성/권한 문제를 먼저 해결

## 3) 워크플로우 변수/시크릿 반영

수동 값 입력:
```bash
tool/ops/bootstrap_backup_health_repo_config.sh \
  --project life-app-prod-8b6e4 \
  --dataset <actual-ga4-export-dataset> \
  --location <actual-bq-location> \
  --repo <owner/repo> \
  --dry-run false
```

자동 탐색 기반 입력:
```bash
tool/ops/bootstrap_backup_health_repo_config.sh \
  --project life-app-prod-8b6e4 \
  --auto-discover \
  --discover-locations US,asia-northeast3 \
  --repo <owner/repo> \
  --dry-run false
```

## 4) health-check 실행 검증

```bash
tool/ops/check_backup_provider_config_health.sh \
  --project life-app-prod-8b6e4 \
  --dataset <actual-ga4-export-dataset> \
  --location <actual-bq-location> \
  --dry-run \
  --markdown docs/review/<date>_backup-provider-health.md \
  --json docs/review/<date>_backup-provider-health.json
```

성공 기준:
- 스크립트가 summary를 출력
- `BigQuery query failed`가 발생하지 않음
- markdown/json 증적 파일 생성

## 5) GitHub Actions 증적

1. `.github/workflows/backup-provider-config-health.yml` 수동 실행
2. artifact(`backup_provider_health.md`, `backup_provider_health.json`) 다운로드
3. schedule 1회 성공 확인
4. `docs/review/2026-03-07_backup-provider-options_ops-handoff-template.md` 증적 링크 채우기

## 6) 현재 확인 결과 (2026-03-09)

- 해소된 선행 이슈:
  - `gcloud auth application-default login --scopes=...analytics.readonly` 반영 완료
  - ADC quota project 설정 완료:
    `gcloud auth application-default set-quota-project life-app-prod-8b6e4`
  - `analyticsadmin.googleapis.com` 활성화 완료
- prod property 확인:
  - GA4 account: `370630755` (`Default Account for Firebase`)
  - prod property: `507768467` (`life-app-prod-8b6e4`)
  - data streams:
    - Android: `12261369031` / package `com.ymcompany.lifeapp`
    - iOS: `12261375653` / bundle `com.ymcompany.lifeapp`
    - Web: `13322298161` / measurement `G-6F7R9GQKMP`
- 현재 API 결과:
  - `analyticsadmin.googleapis.com/v1beta/accountSummaries`: `ok`
  - `firebase.googleapis.com/v1beta1/projects/life-app-prod-8b6e4/analyticsDetails`: `ok`
  - `analyticsadmin.googleapis.com/v1alpha/properties/507768467/bigQueryLinks`: link 1건 확인
    - project: `345179516231` (`life-app-prod-8b6e4`)
    - location: `asia-northeast3`
    - `streamingExportEnabled=true`
  - 해석: BigQuery export link 생성은 완료됐고, 현재는 export dataset이 BigQuery에서 아직 가시화되지 않은 상태로 판단
- BigQuery 쪽 확인:
  - auth prerequisite metadata probe: `ok`
  - 접근 가능한 프로젝트 전체에서 dataset 자동 탐색 결과 매칭 0건
  - 최신 preflight blockers:
    - `bq_source_unresolved`

## 7) 현재 결론

- 지금 단계의 1차 원인은 권한/스코프가 아니라 `BigQuery export dataset 전파 대기`다.
- 따라서 다음 작업은 dataset이 BigQuery에서 실제로 보일 때까지 재확인하는 것이다.
- dataset이 보이기 시작하면 아래 두 값만 확정하면 된다:
  - `BACKUP_HEALTH_BQ_DATASET`
  - `BACKUP_HEALTH_BQ_LOCATION`
