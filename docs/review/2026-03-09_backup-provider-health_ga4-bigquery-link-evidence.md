# Backup Provider Health GA4 BigQuery Link Evidence (2026-03-09)

Status: Active Blocker Confirmed
Owner: Engineering
Related:
- `docs/release_readiness.md`
- `docs/review/2026-03-09_backup-provider-health_preflight_summary.md`
- `docs/review/2026-03-09_backup-provider-health_unblock_action-items.md`
- `tool/ops/diagnose_backup_health_environment.sh`

## 목적

- backup-provider health workflow의 현재 차단 원인이 권한/스코프가 아니라
  `GA4 -> BigQuery export` 미연결임을 증적으로 고정한다.
- 콘솔에서 확인해야 할 정확한 대상(property/project)을 남긴다.

## 확인된 사실

- Firebase/GA4 계정:
  - account id: `370630755`
  - account name: `Default Account for Firebase`
- prod property:
  - property id: `507768467`
  - display name: `life-app-prod-8b6e4`
- prod data streams:
  - Android stream: `12261369031` / `com.ymcompany.lifeapp`
  - iOS stream: `12261375653` / `com.ymcompany.lifeapp`
  - Web stream: `13322298161` / measurement id `G-6F7R9GQKMP`

## API 검증 결과

- `accountSummaries` 호출: 성공
- `firebase analyticsDetails` 호출: 성공
- `properties/507768467/bigQueryLinks` 호출: link 1건 확인
  - link name: `properties/507768467/bigQueryLinks/gG6MZ8K-T_CmOZ_rS-ZjRw`
  - linked project: `345179516231` (`life-app-prod-8b6e4`)
  - location: `asia-northeast3`
  - `streamingExportEnabled=true`
- 해석:
  - Analytics Admin API 접근 자체는 정상
  - prod property의 BigQuery export link 생성은 완료됨

## BigQuery 검증 결과

- auth prerequisite check:
  - `overall_status=ready`
  - `bq_region_metadata_probe.status=ok`
- 공식 문서 기준 예상 dataset 이름:
  - `analytics_507768467` (`analytics_<property_id>`)
- 공식 문서 기준 전파 메모:
  - 초기 export 전파는 최대 48시간이 걸릴 수 있음
  - 첫 데이터는 보통 다음 day's sync 이후 보이기 시작함
- 접근 가능한 GCP 프로젝트:
  - `gen-lang-client-0383256452`
  - `life-app-prod-8b6e4`
  - `life-app-dev`
  - `life-app-ed218`
  - `pivotal-surfer-339212`
  - `rosy-spring-339212`
  - `inductive-talon-337300`
  - `tough-flames-314613`
- 위 범위에서 dataset 자동 탐색 결과:
  - `cross_matched_projects=0`
  - `confirmed_dataset=""`
  - `confirmed_location=""`

## 현재 결론

- 최신 preflight blocker는 `bq_source_unresolved` 1개다.
- 즉 현재는 link 부재가 아니라 export dataset이 BigQuery에 아직 가시화되지 않은 상태다.
- 현재는 dataset/location을 자동 확정할 근거가 없으므로
  `BACKUP_HEALTH_BQ_DATASET`, `BACKUP_HEALTH_BQ_LOCATION`을 임의로 채우면 안 된다.

## 다음 작업

1. BigQuery export dataset이 생성될 때까지 잠시 전파를 기다린다.
2. `bq ls --project_id=life-app-prod-8b6e4` 또는 preflight 재실행으로 dataset 가시화 여부를 확인한다.
3. dataset id가 확인되면 아래를 재실행한다.
   - `tool/ops/run_backup_health_unblock_preflight.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3,asia-northeast1,EU --target-project life-app-prod-8b6e4 --prefix docs/review/$(date +%F)_backup-provider-health_preflight`
   - `tool/ops/run_backup_health_manual_gate_with_snapshots.sh --repo yong6210/LifeAppProject --project life-app-prod-8b6e4 --dataset <confirmed_dataset> --location <confirmed_location> --dry-run true --wait true --prefix docs/review/$(date +%F)_backup-provider-health_manual-gate`
