# Backup Provider Health Unblock Playbook (2026-03-07)

목표:
- Release Readiness 13번(health workflow 변수/시크릿 + 수동 실행 검증) 차단 해소

사전 확인:
- 현재 차단 상태 근거:
  - `docs/review/2026-03-07_backup-provider-health-workflow_checklist.md`
  - `docs/review/2026-03-07_backup-provider-health_env-diagnosis.v8.md`
  - `docs/review/2026-03-07_backup-provider-health_measurement-ids.md`
  - `docs/review/2026-03-07_backup-provider-health_preflight_summary.md`

빠른 재진단(권장):
```bash
tool/ops/run_backup_health_unblock_preflight.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations US,asia-northeast3 \
  --target-project life-app-prod-8b6e4 \
  --prefix docs/review/$(date +%F)_backup-provider-health_preflight
```

## 1) GitHub 인증 확보

둘 중 하나:
1. `gh auth login` 실행
2. `GH_TOKEN` 또는 `GITHUB_TOKEN` 환경 변수 주입 (권장 scope: `repo`, `workflow`)

검증:
```bash
gh auth status -h github.com || true
env | rg '^(GH_TOKEN|GITHUB_TOKEN)=' || true
```

## 2) GA4 -> BigQuery export 실제 dataset/location 확정

최신 진단 기준, 현재 차단의 핵심은 `GA4 -> BigQuery export dataset`이 아직 BigQuery에 보이지 않는 점이다.
- 해소된 항목:
  - GitHub 인증
  - workflow 기본 브랜치 배포
  - ADC quota project 설정
  - Analytics Admin API 활성화
  - auth prerequisite metadata probe
- 최신 상태:
  - prod property: `507768467`
  - linked project: `345179516231` (`life-app-prod-8b6e4`)
  - linked location: `asia-northeast3`
  - `ga4_bigquery_links_status=ok`
  - `ga4_bigquery_links_count=1`
  - preflight blockers:
    `bq_source_unresolved`

따라서 지금은 dataset이 실제로 생성/가시화될 때까지 재확인이 필요하다:
- BigQuery project `life-app-prod-8b6e4`에서 export dataset 생성 여부 확인
- 데이터셋 위치 `asia-northeast3` 기준 재탐색
- 참고 단서(수집 완료):
  - prod measurementId: `G-6F7R9GQKMP`
  - staging measurementId: `G-0Y3613JH8X`
  - dev measurementId: `G-R36PXV9HL6`
  - analyticsPropertyId:
    - dev: `507824767`
    - staging: `507730865`
    - prod: `507768467`
  - preflight dataset 후보군(6종):
    `analytics_233339081421,analytics_345179516231,analytics_403475731321,analytics_507730865,analytics_507768467,analytics_507824767`
  - 위 후보군도 전 프로젝트/리전에서 `Not found: Dataset ...`로 탐지 실패
  - GA4 BigQueryLinks probe는 이제 `ok`이며 link 1건 확인
  - BigQuery Transfer Config probe도 candidate location(US/asia-northeast3)에서 `empty`

확정 후 교차 검증:
```bash
tool/ops/discover_backup_health_bq_cross_project.sh \
  --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 \
  --locations US,asia-northeast3,asia-northeast1,EU
```

analytics property 단서 확인(선택):
```bash
TOKEN="$(gcloud auth application-default print-access-token)"
curl -sS \
  -H "Authorization: Bearer ${TOKEN}" \
  -H "x-goog-user-project: life-app-prod-8b6e4" \
  "https://firebase.googleapis.com/v1beta1/projects/life-app-prod-8b6e4/analyticsDetails"
```

## 3) Repo 변수/시크릿 적용

```bash
tool/ops/bootstrap_backup_health_repo_config.sh \
  --repo yong6210/Flutter_Project_1 \
  --project life-app-prod-8b6e4 \
  --dataset <confirmed_dataset> \
  --location <confirmed_location> \
  --dry-run true \
  --gcp-key-file <path_to_service_account_json>
```

## 4) 수동 게이트 실행

```bash
tool/ops/run_backup_health_workflow_manual_gate.sh \
  --repo yong6210/Flutter_Project_1 \
  --project life-app-prod-8b6e4 \
  --dataset <confirmed_dataset> \
  --location <confirmed_location> \
  --dry-run true \
  --wait
```

참고:
- 최신 스크립트는 `--dataset` 미지정 시 잘못된 기본값을 repo 변수에 강제 저장하지 않음
- 필요 시 `--auto-discover true --discover-locations US,asia-northeast3,...`로 자동 보완 시도 가능
- `--dataset`/`--location` 일부를 먼저 지정하면 auto-discover는 그 입력 범위 안에서만 동작
- 현재는 dataset/location이 BigQuery에 실제로 나타나기 전까지 manual gate를 다시 돌려도 green run이 되지 않음

## 5) 완료 판정

아래 모두 충족 시 Release Readiness 13번 완료:
1. `workflow_dispatch` run id 확보 및 artifact 업로드 확인
2. `backup-provider-config-health.yml` 스케줄 1회 성공 확인
3. 체크리스트/릴리즈 문서 상태 업데이트

권장 증적 파일:
- run URL / run id
- artifact 다운로드 링크
- `docs/release_readiness.md` 상태 업데이트 diff
