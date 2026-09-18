# Backup Provider Health Workflow 체크리스트 (2026-03-07)

Status: Partially Blocked (Step3~4 Completed, Step5 Blocked by GA4 export link/source unresolved for green run)
Scope:
- `docs/release_readiness.md` 체크리스트 13번
- 대상 워크플로우: `.github/workflows/backup-provider-config-health.yml`

사전 조건(14번) 상태:
- `backup_provider_options` remote config gate는 3개 환경 payload 검증 통과(완료).
  - `docs/review/2026-03-07_backup-provider-options_release-gate_snapshot-validation-summary.md`

- [완료] 1. 실행 전제 점검 (`gh`/`gcloud`/repo remote)
- [완료] 2. BigQuery 소스 탐지 (single + cross project)
- [완료] 2-1. BigQuery dataset 전수 열거(events_* 테이블 존재 여부) 탐색
- [완료] 2-2. 통합 환경 진단(v2: cross + enumeration + analytics scope)
- [완료] 2-3. `gh` 인증 경로 확장(`gh auth login` + `GH_TOKEN/GITHUB_TOKEN`) 스크립트 반영
- [완료] 2-4. 통합 환경 진단(v3: GitHub auth 상태 포함) 갱신
- [완료] 2-5. 통합 환경 진단(v4: BQ region metadata 권한 probe 포함) 갱신
- [완료] 2-6. Firebase measurementId/projectNumber/analyticsPropertyId 자동 수집 증적화
- [완료] 2-7. `analytics_<projectNumber>` 후보 강제 탐색 증적화
- [완료] 2-8. Firebase analyticsProperty 기반(`analytics_<propertyId>`) 자동 후보 탐색 반영
- [완료] 2-9. 통합 환경 진단(v5: propertyId heuristic 반영 후 재진단) 갱신
- [완료] 2-10. 차단 해소 preflight 통합 실행 스크립트 추가 및 증적화
- [완료] 2-11. 통합 환경 진단(v6: firebase analyticsDetails 내장 리포트) 갱신
- [완료] 2-12. preflight dataset 후보군 확장(projectNumber + propertyId) 및 재진단 증적화
- [완료] 2-13. 통합 환경 진단(v7: GA4 BigQueryLinks probe 포함) 및 preflight 연동 갱신
- [완료] 2-14. 통합 환경 진단(v8: BQ transfer-config probe 포함) 갱신
- [완료] 2-15. 수동 게이트 스크립트 안전 보강(데이터셋 기본값 강제 저장 제거 + auto-discover 옵션화)
- [완료] 2-16. bootstrap 스크립트 안전 보강(데이터셋 미확정 시 변수 강제 저장 방지)
- [완료] 2-17. 진단 리포트 Markdown here-doc 안전 보강(백틱 이스케이프) 및 v7/v8 재생성
- [완료] 2-18. 2-14~2-17 변경분 셀프체크 보고서 문서화
- [완료] 2-19. auto-discover 입력 경계 보강(dataset/location 지정 시 탐색 범위 고정)
- [완료] 2-20. dataset 미지정 실행 경고 보강(기존 repo 변수 존재 여부 검증)
- [완료] 2-21. GCP 서비스 계정 시크릿 사전검증 보강(누락 시 조기 차단)
- [완료] 2-22. OAuth token scope probe + preflight readiness 확장(analytics scope 누락 정량화)
- [완료] 2-23. 운영자 실행 항목(action-items) 문서화(2026-03-08)
- [완료] 2-24. GitHub repo 상태 스냅샷 스크립트 추가(인증 후 증적 자동 수집)
- [완료] 2-25. preflight blockers/next_actions 자동 분류 추가
- [완료] 2-26. preflight summary 기반 action-items 자동 생성 스크립트 추가
- [완료] 2-27. preflight 재실행(2026-03-08)으로 blocker/action 최신 상태 재검증
- [완료] 2-28. 2026-03-08 preflight 기준 action-items 자동 재생성
- [완료] 2-29. manual gate + 전/후 repo snapshot 통합 실행 래퍼 추가
- [완료] 2-30. unblock iteration 통합 실행 스크립트 추가 + 1회 실행 증적화
- [완료] 2-31. unblock iteration 스크립트 manual-gate 연동 옵션 확장 + 재실행(2026-03-08)
- [완료] 2-32. iteration/action-items에 권장 다음 실행 명령 자동 노출 + 재실행(2026-03-08)
- [완료] 2-33. 사용자 인증 반영 후 iteration 재실행 및 blocker 갱신(2026-03-08)
- [완료] 2-34. Step3 실제 적용 + manual gate 실실행 시도(attempt1/2) 및 신규 차단 원인 확정
- [완료] 2-35. 워크플로우 기본 브랜치 배포(PR #10 병합) + 등록 확인
- [완료] 2-36. manual gate ref 기본값/존재 검증 하드닝
- [완료] 2-37. manual gate run-id 추적 하드닝(URL 파싱 + 생성시각 필터 + retry)
- [완료] 2-38. repo snapshot markdown recent-run 포맷/보간 버그 수정
- [완료] 2-39. manual gate 재검증(attempt7): dispatch + 신규 run 추적 + before/after snapshot 증적화
- [완료] 2-40. failure artifact fallback main 반영(PR #11) + attempt8 artifact 업로드 검증
- [완료] 2-41. ADC quota project/Analytics Admin API 반영 + preflight blocker 재분류(2026-03-09)
- [완료] 2-42. GA4 BigQuery link 생성 확인 + source blocker 단일화(2026-03-09)
- [완료] 3. GitHub Variables/Secrets 적용
- [완료] 4. workflow_dispatch 수동 실행 + artifact 검증
- [차단] 5. confirmed dataset/location 기준 green run 검증

## 1번 완료 반영
- 실행 명령:
  - `gh auth status -h github.com`
  - `git remote -v`
  - `gcloud config get-value project`
- 결과:
  - `gh`: 미인증 (`You are not logged into any GitHub hosts`)
  - repo remote: `origin=https://github.com/yong6210/Flutter_Project_1.git`
  - gcloud active project: `life-app-dev`

## 2번 완료 반영
- 실행 명령:
  - `tool/ops/discover_backup_health_bq_source.sh --project life-app-prod-8b6e4 --locations asia-northeast3,US,asia-northeast1,EU`
  - `tool/ops/discover_backup_health_bq_cross_project.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3,asia-northeast1,EU --json docs/review/2026-03-07_backup-provider-health_bq-cross-discovery.json`
  - `tool/ops/check_backup_provider_config_health.sh --project life-app-prod-8b6e4 --location asia-northeast3 --dry-run`
- 결과:
  - single discovery: `No matching dataset/location found`
  - cross-project discovery: 3개 프로젝트 모두 `match_count=0`
  - local dry-run health check: default dataset(`analytics_life_app_prod_8b6e4`) not found로 실패

## 2번 재시도(범위 확장) 결과
- 실행 명령:
  - `tool/ops/discover_backup_health_bq_cross_project.sh --projects <gcloud projects list 전체> --locations US,asia-northeast3,asia-northeast1,EU --json docs/review/2026-03-07_backup-provider-health_bq-cross-discovery.all-projects.json`
- 스캔 대상:
  - `gen-lang-client-0383256452`
  - `life-app-prod-8b6e4`
  - `life-app-dev`
  - `life-app-ed218`
  - `pivotal-surfer-339212`
  - `rosy-spring-339212`
  - `inductive-talon-337300`
  - `tough-flames-314613`
- 결과:
  - 전 프로젝트 `NO_MATCH` (`match_count=0`)
  - 산출물:
    `docs/review/2026-03-07_backup-provider-health_bq-cross-discovery.all-projects.json`

## 2번 보강 검증(데이터셋 전수 열거) 결과
- 실행 명령:
  - `tool/ops/discover_backup_health_bq_by_enumeration.sh --projects <gcloud projects list 전체> --json docs/review/2026-03-07_backup-provider-health_bq-enumeration-discovery.all-projects.json`
- 결과:
  - `total_projects=8`, `projects_with_events_tables=0`
  - life-app 계열 포함 전 프로젝트에서 `events_*` 테이블 보유 dataset 미발견
  - 요약 문서:
    `docs/review/2026-03-07_backup-provider-health_bq-enumeration-summary.md`

## 2-2번 완료 반영 (통합 환경 진단 v2)
- 실행 명령:
  - `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v2.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v2.json`
- 결과:
  - `cross_discovery.matched_projects=0`
  - `enumeration_discovery.projects_with_events_tables=0`
  - `analytics_admin_probe=error: Request had insufficient authentication scopes.`
  - 최종 상태: `blocked`

## 2-3번 완료 반영 (`gh` 인증 경로 확장)
- 코드 반영:
  - `tool/ops/bootstrap_backup_health_repo_config.sh`
  - `tool/ops/run_backup_health_workflow_manual_gate.sh`
- 반영 내용:
  - `gh auth login` 외 `GH_TOKEN/GITHUB_TOKEN` 환경 변수 인증 허용
  - 도움말(`--help`)에 인증 경로 명시
- 검증:
  - `bash -n tool/ops/bootstrap_backup_health_repo_config.sh`
  - `bash -n tool/ops/run_backup_health_workflow_manual_gate.sh`
  - `tool/ops/run_backup_health_workflow_manual_gate.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true`
  - 결과: 인증 미구성 시 안내 메시지 개선 확인
    (`gh auth login` 또는 `GH_TOKEN/GITHUB_TOKEN` 안내)

## 2-4번 완료 반영 (통합 환경 진단 v3)
- 실행 명령:
  - `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v3.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v3.json`
- 결과:
  - `status=blocked`, `reason=No BigQuery source match found`
  - `cross_discovery.matched_projects=0`
  - `enumeration_discovery.projects_with_events_tables=0`
  - `analytics_admin_probe=error: Request had insufficient authentication scopes.`
  - `github_auth.status=missing`, `github_auth.token_env_present=false`

## 2-5번 완료 반영 (통합 환경 진단 v4)
- 실행 명령:
  - `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v4.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v4.json`
- 결과:
  - `status=blocked`
  - `reason=No BigQuery source match found (region metadata permission denied)`
  - `cross_discovery.matched_projects=0`
  - `enumeration_discovery.projects_with_events_tables=0`
  - `analytics_admin_probe=error: Request had insufficient authentication scopes.`
  - `bq_region_metadata_probe.status=permission_denied` (`US`)
  - `github_auth.status=missing`, `github_auth.token_env_present=false`

## 2-6번 완료 반영 (measurementId/projectNumber/analyticsPropertyId 수집)
- 실행 명령:
  - `tool/ops/collect_firebase_measurement_ids.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --json docs/review/2026-03-07_backup-provider-health_measurement-ids.json --markdown docs/review/2026-03-07_backup-provider-health_measurement-ids.md`
- 결과:
  - dev: `measurement_id=G-R36PXV9HL6`, `project_number=403475731321`
  - staging: `measurement_id=G-0Y3613JH8X`, `project_number=233339081421`
  - prod: `measurement_id=G-6F7R9GQKMP`, `project_number=345179516231`
  - dev/staging/prod `analytics_property_id` 확보:
    `507824767` / `507730865` / `507768467`
  - 자동 후보군(`dataset_candidates`) 생성:
    `analytics_233339081421,analytics_345179516231,analytics_403475731321,analytics_507730865,analytics_507768467,analytics_507824767`

## 2-7번 완료 반영 (`analytics_<projectNumber>` 후보 강제 탐색)
- 실행 명령:
  - `tool/ops/discover_backup_health_bq_source.sh --project life-app-prod-8b6e4 --locations US --datasets analytics_345179516231 --json docs/review/2026-03-07_backup-provider-health_bq-source.projnum-prod.json`
  - `tool/ops/discover_backup_health_bq_cross_project.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3,asia-northeast1,EU --datasets analytics_403475731321,analytics_233339081421,analytics_345179516231 --json docs/review/2026-03-07_backup-provider-health_bq-cross-discovery.project-number-candidates.json`
- 결과:
  - 단일/교차 탐색 모두 `match_count=0`
  - sample error: `Not found: Dataset ...` (후보 데이터셋 부재)

## 2-8번 완료 반영 (`analytics_<propertyId>` 후보 자동 탐색)
- 코드 반영:
  - `tool/ops/discover_backup_health_bq_source.sh`
- 반영 내용:
  - `--datasets` 미지정 시 Firebase API `projects/<id>/analyticsDetails`에서
    `analyticsProperty.id`를 조회해 `analytics_<propertyId>` 후보를 자동 추가
  - 기존 heuristic(`projectId`, `trimmed projectId`, `projectNumber`)와 병합
- 검증:
  - `bash -n tool/ops/discover_backup_health_bq_source.sh`
  - `tool/ops/discover_backup_health_bq_source.sh --project life-app-prod-8b6e4 --locations US,asia-northeast3,asia-northeast1,EU --json docs/review/2026-03-07_backup-provider-health_bq-discovery.with-propertyid-heuristic.json`
- 결과:
  - 후보 dataset에 `analytics_507768467`(prod analyticsProperty id) 포함 확인
  - `analytics_507768467`도 전 location에서 `Not found: Dataset ...`로 매칭 실패

## 2-9번 완료 반영 (통합 환경 진단 v5)
- 실행 명령:
  - `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v5.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v5.json`
- 결과:
  - `status=blocked`
  - `reason=No BigQuery source match found (region metadata permission denied)`
  - `cross_discovery.matched_projects=0`
  - `enumeration_discovery.projects_with_events_tables=0`
  - `analytics_admin_probe=error: Request had insufficient authentication scopes.`
  - `bq_region_metadata_probe.status=permission_denied` (`US`)
  - `github_auth.status=missing`, `github_auth.token_env_present=false`

## 2-10번 완료 반영 (preflight 통합 실행)
- 코드 반영:
  - `tool/ops/run_backup_health_unblock_preflight.sh`
- 실행 명령:
  - `tool/ops/run_backup_health_unblock_preflight.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --prefix docs/review/2026-03-07_backup-provider-health_preflight`
- 결과:
  - `overall_status=blocked`
  - `github_auth_status=missing`
  - `bq_region_metadata_probe_status=permission_denied`
  - `cross_matched_projects(dataset candidates)=0`
  - 산출물:
    - `docs/review/2026-03-07_backup-provider-health_preflight_summary.md`
    - `docs/review/2026-03-07_backup-provider-health_preflight_summary.json`

## 2-11번 완료 반영 (통합 환경 진단 v6)
- 코드 반영:
  - `tool/ops/diagnose_backup_health_environment.sh`
- 반영 내용:
  - Firebase `analyticsDetails`를 진단 리포트에 내장
  - `analyticsProperty.id`, `analyticsAccountId`, `dataset_candidate(analytics_<propertyId>)`를 함께 기록
- 실행 명령:
  - `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v6.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v6.json`
- 결과:
  - `status=blocked`
  - `firebase_analytics_details.status=ok`
  - `firebase_analytics_details.property_id=507768467`
  - `firebase_analytics_details.dataset_candidate=analytics_507768467`
  - `cross_discovery.matched_projects=0`
  - `enumeration_discovery.projects_with_events_tables=0`
  - `bq_region_metadata_probe.status=permission_denied` (`US`)
  - `github_auth.status=missing`, `github_auth.token_env_present=false`

## 2-12번 완료 반영 (preflight 후보군 확장 + 재진단)
- 코드 반영:
  - `tool/ops/collect_firebase_measurement_ids.sh`
  - `tool/ops/run_backup_health_unblock_preflight.sh`
- 반영 내용:
  - measurement 수집 결과에 `analytics_property_id`를 추가하고
    `dataset_candidates(projectNumber + propertyId)`를 자동 생성
  - preflight cross 탐색 입력을 위 `dataset_candidates`로 전환
- 실행 명령:
  - `tool/ops/run_backup_health_unblock_preflight.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --prefix docs/review/2026-03-07_backup-provider-health_preflight`
- 결과:
  - `overall_status=blocked`
  - `dataset_candidates_csv=analytics_233339081421,analytics_345179516231,analytics_403475731321,analytics_507730865,analytics_507768467,analytics_507824767`
  - `cross_matched_projects(dataset candidates)=0`
  - 산출물:
    - `docs/review/2026-03-07_backup-provider-health_preflight_measurement-ids.md`
    - `docs/review/2026-03-07_backup-provider-health_preflight_bq-cross.dataset-candidates.json`
    - `docs/review/2026-03-07_backup-provider-health_preflight_summary.md`

## 2-13번 완료 반영 (통합 환경 진단 v7 + preflight 연동)
- 코드 반영:
  - `tool/ops/diagnose_backup_health_environment.sh`
  - `tool/ops/run_backup_health_unblock_preflight.sh`
- 반영 내용:
  - GA4 Admin `ListBigQueryLinks` probe(`v1alpha/properties/<id>/bigQueryLinks`) 추가
  - 진단 reason에 analytics scope 부족 상태를 반영
  - preflight summary에 `ga4_bigquery_links_*` 필드 연동
- 실행 명령:
  - `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v7.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v7.json`
  - `tool/ops/run_backup_health_unblock_preflight.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --prefix docs/review/2026-03-07_backup-provider-health_preflight`
- 결과:
  - `diagnosis_reason=No BigQuery source match found (analytics scope insufficient + region metadata permission denied)`
  - `ga4_bigquery_links_probe.status=error`
  - `ga4_bigquery_links_probe.message=Request had insufficient authentication scopes.`
  - `preflight.readiness.ga4_bigquery_links_status=error`
  - `preflight.readiness.ga4_bigquery_links_count=0`

## 2-14번 완료 반영 (통합 환경 진단 v8: transfer-config probe)
- 코드 반영:
  - `tool/ops/diagnose_backup_health_environment.sh`
- 반영 내용:
  - `bq ls --transfer_config` 기반 BigQuery Transfer Config probe 추가
  - candidate location별 transfer config 존재 여부/소스/대상 dataset을 진단 리포트에 기록
  - transfer config 존재 시 `partial_ready`로 승격 가능한 판정 경로 추가
- 실행 명령:
  - `bash -n tool/ops/diagnose_backup_health_environment.sh`
  - `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v8.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v8.json`
  - `tool/ops/run_backup_health_unblock_preflight.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --prefix docs/review/2026-03-07_backup-provider-health_preflight`
- 결과:
  - `bq_transfer_config_probe.status=empty`
  - `bq_transfer_config_probe.total=0`
  - `bq_transfer_config_probe.message=no transfer configs in candidate locations`
  - `preflight.readiness.bq_transfer_config_probe_status=empty`
  - `preflight.readiness.bq_transfer_config_probe_total=0`
  - preflight 재생성 후에도 `overall_status=blocked` 유지

## 2-15번 완료 반영 (수동 게이트 스크립트 안전 보강)
- 코드 반영:
  - `tool/ops/run_backup_health_workflow_manual_gate.sh`
- 반영 내용:
  - `--dataset` 미지정 시 `analytics_<project>` 기본값을 강제 저장하지 않도록 변경
  - `BACKUP_HEALTH_BQ_DATASET` 변수 업데이트를 dataset 값이 있을 때만 수행
  - workflow_dispatch 입력에 dataset/location을 값이 있을 때만 전달
  - `--auto-discover`/`--discover-locations` 옵션 추가(미지정 값 자동 보완 시도)
  - auto-discover 경로에서 `jq` 의존성/빈 JSON 방어 처리 추가
- 검증:
  - `bash -n tool/ops/run_backup_health_workflow_manual_gate.sh`
  - `tool/ops/run_backup_health_workflow_manual_gate.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --auto-discover true`
- 결과:
  - 구문 검증 통과
  - 인증 미구성 환경에서 기존 가드 메시지로 안전 중단
    (`GitHub auth missing. Run: gh auth login`)

## 2-16번 완료 반영 (bootstrap 스크립트 안전 보강)
- 코드 반영:
  - `tool/ops/bootstrap_backup_health_repo_config.sh`
- 반영 내용:
  - `--dataset` 미지정 시 `analytics_<project>` 기본값을 강제 생성/저장하지 않도록 변경
  - `BACKUP_HEALTH_BQ_DATASET` 변수 업데이트를 dataset 값이 있는 경우에만 수행
  - `--print-only` 출력도 dataset 미확정 상태를 그대로 반영
- 검증:
  - `bash -n tool/ops/bootstrap_backup_health_repo_config.sh`
  - `tool/ops/bootstrap_backup_health_repo_config.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --print-only`
- 결과:
  - 구문 검증 통과
  - print-only 결과에서 `BACKUP_HEALTH_BQ_DATASET` 설정 명령이 제거되어
    미확정 데이터셋 오설정 리스크 차단 확인

## 2-17번 완료 반영 (Markdown here-doc 안전 보강)
- 코드 반영:
  - `tool/ops/diagnose_backup_health_environment.sh`
- 반영 내용:
  - Markdown `cat <<EOF` 블록의 Next Action 텍스트에서
    백틱 미이스케이프로 인한 command substitution 위험 제거
  - `analytics.readonly`, `analytics.edit`, `gh auth login`, `GH_TOKEN/GITHUB_TOKEN`
    표현을 이스케이프 처리
- 검증:
  - `bash -n tool/ops/diagnose_backup_health_environment.sh`
  - `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v7.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v7.json`
  - `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v8.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v8.json`
- 결과:
  - 보고서 생성 시 의도치 않은 명령 실행 없이 markdown 출력 정상
  - `v7/v8` 진단 산출물 재생성 완료

## 2-18번 완료 반영 (셀프체크 보고서 문서화)
- 문서 반영:
  - `docs/review/2026-03-08_backup-provider-health_script-hardening_self-check-report.md`
- 반영 내용:
  - 2-14~2-17 단계의 누락/예외/보안/규칙 준수 기준 셀프체크를
    보고서 형식으로 고정하고 검증 명령/남은 차단을 명시

## 2-19번 완료 반영 (auto-discover 입력 경계 보강)
- 코드 반영:
  - `tool/ops/run_backup_health_workflow_manual_gate.sh`
  - `tool/ops/bootstrap_backup_health_repo_config.sh`
- 반영 내용:
  - `DATASET`이 지정된 경우 discovery 호출에 `--datasets <DATASET>` 전달
  - `BQ_LOCATION`이 지정된 경우 discovery location을 해당 값으로 고정
  - 즉, 부분 지정 상태에서 unrelated 후보로 auto-discover가 흔들리는 케이스 차단
- 검증:
  - `bash -n tool/ops/run_backup_health_workflow_manual_gate.sh`
  - `bash -n tool/ops/bootstrap_backup_health_repo_config.sh`
  - `tool/ops/bootstrap_backup_health_repo_config.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dataset analytics_507768467 --location US --dry-run true --print-only`
- 결과:
  - 구문 검증 통과
  - print-only 출력에서 지정 입력 기준 variable 설정 명령 생성 확인

## 2-20번 완료 반영 (dataset 미지정 실행 경고 보강)
- 코드 반영:
  - `tool/ops/run_backup_health_workflow_manual_gate.sh`
  - `tool/ops/bootstrap_backup_health_repo_config.sh`
- 반영 내용:
  - dataset이 미지정인 실행에서 repo 변수 `BACKUP_HEALTH_BQ_DATASET` 존재 여부를 조회
  - 변수 부재 시 워크플로우 기본 fallback 위험 경고를 출력
  - bootstrap `--print-only` 출력에 dataset 미갱신 note를 명시
- 검증:
  - `bash -n tool/ops/run_backup_health_workflow_manual_gate.sh`
  - `bash -n tool/ops/bootstrap_backup_health_repo_config.sh`
  - `tool/ops/bootstrap_backup_health_repo_config.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --print-only`
- 결과:
  - 구문 검증 통과
  - print-only 출력에 dataset 미갱신 note가 노출됨

## 2-21번 완료 반영 (GCP 서비스 계정 시크릿 사전검증 보강)
- 코드 반영:
  - `tool/ops/run_backup_health_workflow_manual_gate.sh`
  - `tool/ops/bootstrap_backup_health_repo_config.sh`
- 반영 내용:
  - 수동 게이트 스크립트에서 `GCP_SERVICE_ACCOUNT_KEY` 존재 여부를
    `gh secret list --json name`로 확인하고, 미존재 시 workflow 실행 전 즉시 실패 처리
  - bootstrap 스크립트는 `--gcp-key-file` 미지정 시
    `gh secret list` 검증 명령을 print-only 계획에 포함
    (실행 모드에서는 secret 존재 여부를 확인해 경고 출력)
- 검증:
  - `bash -n tool/ops/run_backup_health_workflow_manual_gate.sh`
  - `bash -n tool/ops/bootstrap_backup_health_repo_config.sh`
  - `tool/ops/bootstrap_backup_health_repo_config.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --print-only`
- 결과:
  - 구문 검증 통과
  - print-only 계획에 secret 검증 명령이 노출됨

## 2-22번 완료 반영 (OAuth scope probe + preflight readiness 확장)
- 코드 반영:
  - `tool/ops/diagnose_backup_health_environment.sh`
  - `tool/ops/run_backup_health_unblock_preflight.sh`
- 반영 내용:
  - `oauth2.googleapis.com/tokeninfo` 기반 access token scope probe 추가
  - `analytics.readonly`/`analytics.edit` 보유 여부를 진단 결과에 명시
  - preflight readiness에 `oauth_token_probe_*`/`oauth_has_analytics_*` 필드 반영
  - `bq_transfer_config_probe.datasets_csv`를 preflight 후보군에 병합(존재 시 교차탐색 자동 확장)
- 검증:
  - `bash -n tool/ops/diagnose_backup_health_environment.sh`
  - `bash -n tool/ops/run_backup_health_unblock_preflight.sh`
  - `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v8.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v8.json`
  - `tool/ops/run_backup_health_unblock_preflight.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --prefix docs/review/2026-03-07_backup-provider-health_preflight`
- 결과:
  - `oauth_token_probe.status=ok`
  - `oauth_token_probe.scopes_csv`에 analytics scope 미포함 확인
  - `oauth_has_analytics_readonly=false`, `oauth_has_analytics_edit=false`
  - `diagnosis_reason=No BigQuery source match found (analytics scope missing + region metadata permission denied)`
  - `preflight.readiness.oauth_token_probe_status=ok`
  - `preflight.readiness.bq_transfer_config_probe_status=empty`

## 2-23번 완료 반영 (운영자 실행 항목 문서화)
- 문서 반영:
  - `docs/review/2026-03-08_backup-provider-health_unblock_action-items.md`
- 반영 내용:
  - 최신 preflight/v8 진단 결과를 기준으로
    인증/권한/재실행/수동게이트 절차를 명령 단위로 고정
  - 완료 판정 조건을 `preflight` 필드 기준으로 명시

## 2-24번 완료 반영 (GitHub repo 상태 스냅샷 스크립트 추가)
- 코드 반영:
  - `tool/ops/capture_backup_health_repo_state.sh`
- 반영 내용:
  - repo 변수/시크릿/최근 워크플로우 실행 상태를 JSON/Markdown으로 증적화
  - 필수 항목(`BACKUP_HEALTH_*`, `GCP_SERVICE_ACCOUNT_KEY`) 존재 여부를 요약에 포함
  - 인증 미구성 시 가드 메시지로 조기 종료
- 검증:
  - `bash -n tool/ops/capture_backup_health_repo_state.sh`
  - `tool/ops/capture_backup_health_repo_state.sh --repo yong6210/Flutter_Project_1 --json docs/review/2026-03-08_backup-provider-health_repo-state-snapshot.json --markdown docs/review/2026-03-08_backup-provider-health_repo-state-snapshot.md`
- 결과:
  - 구문 검증 통과
  - 인증 미구성 환경에서 가드 메시지로 안전 중단 확인

## 2-25번 완료 반영 (preflight blockers/next_actions 자동 분류)
- 코드 반영:
  - `tool/ops/run_backup_health_unblock_preflight.sh`
- 반영 내용:
  - preflight summary JSON/Markdown에 `blockers`, `next_actions` 자동 분류 추가
  - readiness 신호(`github_auth`, `oauth analytics scope`, `ga4 links`, `transfer-config`, `metadata probe`, `source resolved`) 기반으로
    실행 우선순위를 기계 판독 가능 형태로 고정
- 검증:
  - `bash -n tool/ops/run_backup_health_unblock_preflight.sh`
  - `tool/ops/run_backup_health_unblock_preflight.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --prefix docs/review/2026-03-07_backup-provider-health_preflight`
- 결과:
  - `preflight_summary.json.blockers`:
    `github_auth_missing,analytics_scope_missing,bq_region_metadata_permission_denied,ga4_bigquery_links_probe_error,bq_transfer_configs_not_found,bq_source_unresolved`
  - `preflight_summary.json.next_actions`:
    `configure_github_auth,reauth_with_analytics_scope,grant_bigquery_metadata_permissions,confirm_ga4_export_destination,rerun_preflight_after_fixes`

## 2-26번 완료 반영 (preflight summary -> action-items 자동 생성)
- 코드 반영:
  - `tool/ops/generate_backup_health_unblock_action_items.sh`
- 반영 내용:
  - `preflight_summary.json`의 `blockers`/`next_actions`를 파싱해
    운영자 실행 문서를 자동 생성
  - action code별 명령 템플릿을 고정해
    수동 문서 편집 없이 최신 차단 상태를 즉시 반영
  - macOS 기본 `bash`(3.2) 호환:
    `mapfile` 미사용 + heredoc backtick command-substitution 이슈 제거
- 검증:
  - `bash -n tool/ops/generate_backup_health_unblock_action_items.sh`
  - `tool/ops/generate_backup_health_unblock_action_items.sh --summary-json docs/review/2026-03-08_backup-provider-health_preflight_summary.json --markdown docs/review/2026-03-08_backup-provider-health_unblock_action-items.md --repo yong6210/Flutter_Project_1 --preflight-prefix docs/review/2026-03-08_backup-provider-health_preflight`
- 결과:
  - `docs/review/2026-03-08_backup-provider-health_unblock_action-items.md`가
    preflight summary 기준으로 재생성됨
  - 현재 반영된 blocker/action:
    - blockers:
      `github_auth_missing,analytics_scope_missing,bq_region_metadata_permission_denied,ga4_bigquery_links_probe_error,bq_transfer_configs_not_found,bq_source_unresolved`
    - next_actions:
      `configure_github_auth,reauth_with_analytics_scope,grant_bigquery_metadata_permissions,confirm_ga4_export_destination,rerun_preflight_after_fixes`

## 2-27번 완료 반영 (preflight 재실행, 2026-03-08)
- 실행 명령:
  - `tool/ops/run_backup_health_unblock_preflight.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --prefix docs/review/2026-03-08_backup-provider-health_preflight`
- 결과:
  - `overall_status=blocked`
  - `generated_at=2026-03-08T13:52:49Z`
  - `github_auth_status=missing`
  - `oauth_has_analytics_readonly=false`
  - `oauth_has_analytics_edit=false`
  - `ga4_bigquery_links_status=error`
  - `bq_transfer_config_probe_status=empty`
  - `cross_matched_projects(dataset candidates)=0`
  - `blockers`:
    `github_auth_missing,analytics_scope_missing,bq_region_metadata_permission_denied,ga4_bigquery_links_probe_error,bq_transfer_configs_not_found,bq_source_unresolved`
  - `next_actions`:
    `configure_github_auth,reauth_with_analytics_scope,grant_bigquery_metadata_permissions,confirm_ga4_export_destination,rerun_preflight_after_fixes`
- 산출물:
  - `docs/review/2026-03-08_backup-provider-health_preflight_summary.md`
  - `docs/review/2026-03-08_backup-provider-health_preflight_summary.json`
  - `docs/review/2026-03-08_backup-provider-health_preflight_env-diagnosis.md`
  - `docs/review/2026-03-08_backup-provider-health_preflight_env-diagnosis.json`

## 2-28번 완료 반영 (action-items 자동 재생성, 2026-03-08 기준)
- 실행 명령:
  - `tool/ops/generate_backup_health_unblock_action_items.sh --summary-json docs/review/2026-03-08_backup-provider-health_preflight_summary.json --markdown docs/review/2026-03-08_backup-provider-health_unblock_action-items.md --repo yong6210/Flutter_Project_1 --preflight-prefix docs/review/2026-03-08_backup-provider-health_preflight`
- 결과:
  - `docs/review/2026-03-08_backup-provider-health_unblock_action-items.md`가
    최신 preflight(2026-03-08) blocker/action 기준으로 재생성됨

## 2-29번 완료 반영 (manual gate + snapshot 통합 래퍼)
- 코드 반영:
  - `tool/ops/run_backup_health_manual_gate_with_snapshots.sh`
- 반영 내용:
  - manual gate 실행 전/후 `capture_backup_health_repo_state.sh`를 자동 호출
  - 실행 로그(`*_manual-gate.log`)와 before/after snapshot을 한 prefix로 저장
  - 인증 미구성 시 즉시 가드 중단
- 검증:
  - `bash -n tool/ops/run_backup_health_manual_gate_with_snapshots.sh`
  - `tool/ops/run_backup_health_manual_gate_with_snapshots.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --wait true`
- 결과:
  - 구문 검증 통과
  - 인증 미구성 환경에서 가드 메시지로 안전 중단 확인

## 2-30번 완료 반영 (unblock iteration 통합 실행 자동화)
- 코드 반영:
  - `tool/ops/run_backup_health_unblock_iteration.sh`
- 반영 내용:
  - `auth prereq check -> preflight -> action-items 생성 -> iteration summary 작성`을
    단일 명령으로 묶는 통합 실행 스크립트 추가
  - 단계별 exit code/status/blockers/next_actions를
    `*_unblock-iteration_summary.{md,json}`로 고정 저장
- 검증:
  - `bash -n tool/ops/run_backup_health_unblock_iteration.sh`
  - `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/Flutter_Project_1 --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --date-tag 2026-03-08`
- 결과:
  - `overall_status=blocked`
  - `auth_prereq_check.exit_code=1`, `preflight.exit_code=1`
  - preflight blocker/action은 기존 최신 값과 동일
  - 산출물:
    - `docs/review/2026-03-08_backup-provider-health_unblock-iteration_summary.md`
    - `docs/review/2026-03-08_backup-provider-health_unblock-iteration_summary.json`

## 2-31번 완료 반영 (iteration 스크립트 manual-gate 연동 옵션 확장 + 재실행)
- 코드 반영:
  - `tool/ops/run_backup_health_unblock_iteration.sh`
  - `tool/ops/generate_backup_health_unblock_action_items.sh`
- 반영 내용:
  - iteration 스크립트에 `--attempt-manual-gate-if-ready` 옵션 추가
  - preflight가 `ready_for_manual_gate`일 때만
    `run_backup_health_manual_gate_with_snapshots.sh`를 선택 실행하도록 확장
  - iteration summary에 `step_status.manual_gate`(attempted/status/reason/exit_code)와
    manual-gate 아티팩트 경로 필드 추가
  - action-items 문서에 “빠른 재실행(권장)” 통합 명령 자동 삽입
- 검증:
  - `bash -n tool/ops/run_backup_health_unblock_iteration.sh`
  - `bash -n tool/ops/generate_backup_health_unblock_action_items.sh`
  - `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/Flutter_Project_1 --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --date-tag 2026-03-08`
  - `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/Flutter_Project_1 --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --date-tag 2026-03-08 --attempt-manual-gate-if-ready true`
- 결과:
  - `generated_at=2026-03-08T14:28:34Z`
  - `overall_status=blocked`
  - `step_status.manual_gate.attempted=false`
  - `step_status.manual_gate.status=skipped`
  - `step_status.manual_gate.reason=preflight not ready_for_manual_gate`
  - 산출물:
    - `docs/review/2026-03-08_backup-provider-health_unblock-iteration_summary.md`
    - `docs/review/2026-03-08_backup-provider-health_unblock-iteration_summary.json`
    - `docs/review/2026-03-08_backup-provider-health_unblock_action-items.md`

## 2-32번 완료 반영 (권장 다음 실행 명령 자동 노출)
- 코드 반영:
  - `tool/ops/run_backup_health_unblock_iteration.sh`
  - `tool/ops/generate_backup_health_unblock_action_items.sh`
- 반영 내용:
  - action-items의 “빠른 재실행(권장)” 명령에
    `--attempt-manual-gate-if-ready true`를 기본 포함
  - iteration summary(JSON/Markdown)에
    `recommended_rerun_command` / `## Recommended Next Command` 추가
- 검증:
  - `bash -n tool/ops/generate_backup_health_unblock_action_items.sh`
  - `bash -n tool/ops/run_backup_health_unblock_iteration.sh`
  - `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/Flutter_Project_1 --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --date-tag 2026-03-08 --attempt-manual-gate-if-ready true`
- 결과:
  - `generated_at=2026-03-08T14:28:34Z`
  - `unblock_action-items.md`에 권장 1회 명령 섹션 반영
  - `unblock-iteration_summary.json`에 `recommended_rerun_command` 반영

## 2-33번 완료 반영 (사용자 인증 반영 후 최신 상태 재검증)
- 실행 명령:
  - `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/Flutter_Project_1 --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --date-tag 2026-03-08 --attempt-manual-gate-if-ready true`
- 결과:
  - `generated_at=2026-03-08T14:48:13Z`
  - `overall_status=blocked`
  - `github_auth_status=authenticated` (`github_auth_missing` 해소)
  - 최신 blockers:
    `analytics_scope_missing,bq_region_metadata_permission_denied,ga4_bigquery_links_probe_error,bq_transfer_configs_not_found,bq_source_unresolved`
  - 최신 next_actions:
    `reauth_with_analytics_scope,grant_bigquery_metadata_permissions,confirm_ga4_export_destination,rerun_preflight_after_fixes`
  - `step_status.manual_gate.status=skipped` (reason: `preflight not ready_for_manual_gate`)

## 2-34번 완료 반영 (Step3 적용 + manual gate 실실행 시도)
- 실행 명령:
  - `tool/ops/bootstrap_backup_health_repo_config.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --gcp-key-file /tmp/life-app-backup-health-sa.XXXXXX.json`
  - `tool/ops/capture_backup_health_repo_state.sh --repo yong6210/Flutter_Project_1 --workflow backup-provider-config-health.yml --json docs/review/2026-03-08_backup-provider-health_repo-state-snapshot.post-step3.json --markdown docs/review/2026-03-08_backup-provider-health_repo-state-snapshot.post-step3.md`
  - `tool/ops/run_backup_health_manual_gate_with_snapshots.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --wait true --prefix docs/review/2026-03-08_backup-provider-health_manual-gate.attempt1`
  - `tool/ops/run_backup_health_manual_gate_with_snapshots.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --wait false --prefix docs/review/2026-03-08_backup-provider-health_manual-gate.attempt2`
- 결과:
  - Step3 적용 완료:
    - `BACKUP_HEALTH_GCP_PROJECT=true`
    - `BACKUP_HEALTH_DRY_RUN=true`
    - `GCP_SERVICE_ACCOUNT_KEY=true`
    - 근거: `docs/review/2026-03-08_backup-provider-health_repo-state-snapshot.post-step3.{md,json}`
  - Step4 실실행 시도 결과:
    - attempt1: dispatch 단계에서 `HTTP 404 workflow ... not found on the default branch`
    - attempt2(가드 보강 후): `Workflow file not found on repo (.github/workflows/backup-provider-config-health.yml) for ref 'main'`
    - 근거: `docs/review/2026-03-08_backup-provider-health_manual-gate.attempt2_manual-gate.log`

## 2-35번 완료 반영 (워크플로우 기본 브랜치 배포)
- 실행 명령:
  - `gh pr create --repo yong6210/LifeAppProject --base main --head codex/backup-health-workflow-publish ...`
  - `gh pr merge 10 --repo yong6210/LifeAppProject --squash --delete-branch`
  - `gh workflow list --repo yong6210/LifeAppProject`
- 결과:
  - PR #10 병합 완료: `https://github.com/yong6210/LifeAppProject/pull/10`
  - merge commit: `11d4065c50a88d31bacdb6899bb0bb7792c270a2`
  - workflow registry 확인:
    - `Backup Provider Config Health` active
    - `CI` active

## 2-36~2-38번 완료 반영 (manual gate/snapshot 스크립트 하드닝)
- 코드 반영:
  - `tool/ops/run_backup_health_workflow_manual_gate.sh`
  - `tool/ops/run_backup_health_manual_gate_with_snapshots.sh`
  - `tool/ops/capture_backup_health_repo_state.sh`
  - `tool/ops/check_backup_provider_config_health.sh`
- 반영 내용:
  - `--ref` 미지정 시 현재 브랜치가 아닌 repo default branch를 기본값으로 사용.
  - dispatch 전 `ref` 존재 여부를 API로 검증해 422를 사전 차단.
  - `gh workflow run` 출력 URL에서 run id를 우선 추출하고,
    fallback 조회 시 `dispatch_started_at` 기준 필터 + retry 적용.
  - snapshot markdown의 recent-runs jq 보간 버그 수정.
  - health-check 스크립트에 BigQuery 실패/무데이터 시 markdown/json fallback 증적 생성 로직 추가(로컬 반영).
- 검증:
  - `bash -n tool/ops/run_backup_health_workflow_manual_gate.sh`
  - `bash -n tool/ops/run_backup_health_manual_gate_with_snapshots.sh`
  - `bash -n tool/ops/capture_backup_health_repo_state.sh`
  - `bash -n tool/ops/check_backup_provider_config_health.sh`
  - `tool/ops/capture_backup_health_repo_state.sh --repo yong6210/LifeAppProject --workflow backup-provider-config-health.yml --limit 1 --markdown /tmp/backup_health_snapshot_test.md --json /tmp/backup_health_snapshot_test.json`

## 2-39번 완료 반영 (manual gate 재검증: attempt7)
- 실행 명령:
  - `tool/ops/run_backup_health_manual_gate_with_snapshots.sh --repo yong6210/LifeAppProject --project life-app-prod-8b6e4 --dry-run true --prefix docs/review/2026-03-09_backup-provider-health_manual-gate.attempt7`
  - `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/LifeAppProject --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --date-tag 2026-03-09 --attempt-manual-gate-if-ready true`
- 결과:
  - dispatch 성공 + 신규 run 추적 성공:
    - run url: `https://github.com/yong6210/LifeAppProject/actions/runs/22823646058`
    - `Run started: 22823646058` 확인
  - attempt7 산출물:
    - `docs/review/2026-03-09_backup-provider-health_manual-gate.attempt7_manual-gate.log`
    - `docs/review/2026-03-09_backup-provider-health_manual-gate.attempt7_repo-state.before.{md,json}`
    - `docs/review/2026-03-09_backup-provider-health_manual-gate.attempt7_repo-state.after.{md,json}`
  - 2026-03-09 preflight/iteration 재생성:
    - `docs/review/2026-03-09_backup-provider-health_preflight_summary.{md,json}`
    - `docs/review/2026-03-09_backup-provider-health_unblock_action-items.md`
    - `docs/review/2026-03-09_backup-provider-health_unblock-iteration_summary.{md,json}`
  - 상태 요약:
    - workflow publish blocker 해소됨
    - preflight `overall_status=blocked` 유지
    - blockers:
      `bq_region_metadata_permission_denied,ga4_bigquery_links_probe_error,bq_transfer_configs_not_found,bq_source_unresolved`

## 2-40번 완료 반영 (failure artifact fallback main 반영 + attempt8 검증)
- 실행 명령:
  - `gh pr create --repo yong6210/LifeAppProject --base main --head codex/backup-health-gate-hardening --title "Emit backup health evidence on failure/no-data" ...`
  - `gh pr merge 11 --repo yong6210/LifeAppProject --squash --delete-branch`
  - `tool/ops/run_backup_health_manual_gate_with_snapshots.sh --repo yong6210/LifeAppProject --project life-app-prod-8b6e4 --dry-run true --prefix docs/review/2026-03-09_backup-provider-health_manual-gate.attempt8`
  - `gh api repos/yong6210/LifeAppProject/actions/runs/22823825361/artifacts`
- 결과:
  - PR #11 병합 완료:
    - `https://github.com/yong6210/LifeAppProject/pull/11`
  - attempt8 run:
    - `https://github.com/yong6210/LifeAppProject/actions/runs/22823825361`
    - workflow conclusion: `failure` (threshold breach)
    - artifact: `backup-provider-health-22823825361` (id=`5818538046`, size=`597`)
  - 기존 경고(`No files were found with the provided path`)는 재현되지 않음
  - attempt8 산출물:
    - `docs/review/2026-03-09_backup-provider-health_manual-gate.attempt8_manual-gate.log`
    - `docs/review/2026-03-09_backup-provider-health_manual-gate.attempt8_repo-state.before.{md,json}`
    - `docs/review/2026-03-09_backup-provider-health_manual-gate.attempt8_repo-state.after.{md,json}`

## 2-41번 완료 반영 (ADC quota project/Analytics Admin API 반영 + blocker 재분류)
- 실행 명령:
  - `gcloud auth application-default set-quota-project life-app-prod-8b6e4`
  - `gcloud services enable analyticsadmin.googleapis.com --project life-app-prod-8b6e4`
  - `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/LifeAppProject --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --date-tag 2026-03-09 --attempt-manual-gate-if-ready true`
- 결과:
  - `auth-prereq`:
    - `overall_status=ready`
    - `token_source=application_default`
    - `bq_region_metadata_probe.status=ok`
  - `preflight`:
    - `generated_at=2026-03-08T15:24:57Z`
    - `analytics_admin_probe.status=ok`
    - `firebase_analytics_details.property_id=507768467`
    - `ga4_bigquery_links_status=not_linked_or_unavailable` (`count=0`)
    - 최신 blockers:
      `ga4_bigquery_export_not_linked,bq_source_unresolved`
    - 최신 next_actions:
      `confirm_ga4_export_destination,rerun_preflight_after_fixes`
  - 해석:
    - OAuth scope/ADC quota project/API 활성화 문제는 해소됨
    - 현재 1차 원인은 `GA4 -> BigQuery export` 미연결 또는 비가시 상태

## 2-42번 완료 반영 (GA4 BigQuery link 생성 확인 + source blocker 단일화)
- 실행 명령:
  - `curl -H "Authorization: Bearer $(gcloud auth application-default print-access-token)" -H "x-goog-user-project: life-app-prod-8b6e4" "https://analyticsadmin.googleapis.com/v1alpha/properties/507768467/bigQueryLinks"`
  - `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/LifeAppProject --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations asia-northeast3,US,asia-northeast1,EU --date-tag 2026-03-09 --attempt-manual-gate-if-ready true`
- 결과:
  - BigQuery link 생성 확인:
    - property: `507768467`
    - project: `345179516231` (`life-app-prod-8b6e4`)
    - location: `asia-northeast3`
    - `streamingExportEnabled=true`
  - 최신 preflight:
    - `generated_at=2026-03-08T16:14:53Z`
    - `ga4_bigquery_links_status=ok`
    - `ga4_bigquery_links_count=1`
    - 최신 blockers:
      `bq_source_unresolved`
  - 해석:
    - link 생성은 완료됐지만 export dataset이 BigQuery에 아직 보이지 않아
      source만 미확정 상태

## 3번 완료 반영 (GitHub Variables/Secrets 적용)
- 완료 상태:
  - `BACKUP_HEALTH_GCP_PROJECT=life-app-prod-8b6e4`
  - `BACKUP_HEALTH_DRY_RUN=true`
  - `GCP_SERVICE_ACCOUNT_KEY` secret 주입 완료
- 미설정(의도적 보류):
  - `BACKUP_HEALTH_BQ_DATASET`, `BACKUP_HEALTH_BQ_LOCATION`
  - 이유: GA4 export dataset/location 미확정 상태에서 오설정 방지
- 검증 산출물:
  - `docs/review/2026-03-08_backup-provider-health_repo-state-snapshot.pre-step3.{md,json}`
  - `docs/review/2026-03-08_backup-provider-health_repo-state-snapshot.post-step3.{md,json}`

## 5번 차단 원인 (최신, 2026-03-08T16:14:53Z)
1. GA4 BigQuery link는 생성됐지만 export dataset이 아직 BigQuery에서 비가시
- `analytics_admin_probe.status=ok`, `firebase_analytics_details.status=ok`로
  Analytics Admin/Firebase 진입 자체는 정상
- `ga4_bigquery_links_status=ok`, `count=1`로
  property `507768467` 기준 BigQuery export link 생성은 확인됨
- link 상세:
  - project: `345179516231` (`life-app-prod-8b6e4`)
  - location: `asia-northeast3`
  - `streamingExportEnabled=true`
- `analytics_<propertyId>` 후보(`analytics_507768467`) 포함 후보군 탐색도 전 프로젝트/리전에서
  dataset not found로 종결
- `cross_matched_projects=0`, `confirmed_dataset/location` 미확정으로
  health-check 입력값을 자동 확정할 수 없음
- 해석:
  - 현재는 link 생성 직후라 export dataset 생성/전파 대기 구간으로 판단

2. workflow run은 실행되지만 green 결론 미충족
- attempt8 기준 dispatch/run 추적/artifact 업로드는 모두 정상.
- 다만 `BACKUP_HEALTH_BQ_DATASET/BQ_LOCATION`이 미확정이라
  health-check가 threshold breach(`exit_code=1`)로 종료됨.
- 근거:
  - run: `https://github.com/yong6210/LifeAppProject/actions/runs/22823825361`
  - preflight blockers:
    `bq_source_unresolved`

참고:
- workflow 미배포 차단은 해소됨(PR #10 merge).
- GitHub 인증 차단(`github_auth_missing`)도 해소됨(`github_auth_status=authenticated`).
- OAuth analytics scope/ADC quota project/Analytics Admin API 차단도 해소됨.
- GA4 BigQuery link 생성도 완료됨.
- Step3(Variables/Secrets 적용) 완료 상태 유지.
- failure artifact 부재 문제도 해소됨(PR #11 merge + attempt8 artifact 확인).

## 차단 해소 준비(사전 자동화)
- 생성 아티팩트:
  - `docs/review/2026-03-07_backup-provider-health-workflow_bootstrap-printonly.txt`
    - `bootstrap_backup_health_repo_config.sh --print-only` 기준 예상 `gh` 명령
  - `docs/review/2026-03-07_backup-provider-health_unblock-playbook.md`
    - 인증/데이터셋 확정/수동게이트 재개 순서 고정 플레이북
  - `tool/ops/run_backup_health_workflow_manual_gate.sh`
    - 변수/시크릿 주입 + workflow_dispatch + 실행 상태 조회 자동화 스크립트
  - `tool/ops/run_backup_health_manual_gate_with_snapshots.sh`
    - manual gate + 전/후 repo 상태 스냅샷/로그 통합 수집 래퍼
- 현재 상태:
  - GitHub 인증/Step3 변수·시크릿 적용은 완료
  - Step4(dispatch/run 추적 + artifact 검증)는 완료
  - Step5(green run)는 GA4/BQ source 미확정으로 보류

## 재개 조건 (승인 후)
1. prod GA4 export dataset/location 확정 또는 GA4 BigQuery link 생성
2. preflight 재실행으로 `confirmed_dataset/location` 또는 cross-project 후보 확인
3. 아래 순서 실행
   - `tool/ops/run_backup_health_manual_gate_with_snapshots.sh --repo yong6210/LifeAppProject --project life-app-prod-8b6e4 --dataset <confirmed_dataset> --location <confirmed_location> --dry-run true --wait true --prefix docs/review/<date>_backup-provider-health_manual-gate`
   - `docs/review/<date>_backup-provider-health_manual-gate_manual-gate.log` / `repo-state.before|after`로 run/artifact/변수 정합성 검증
