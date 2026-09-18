# Backup Provider Health 스크립트 하드닝 셀프체크 보고서 (2026-03-08)

Status: In Progress (Workflow Publish/Artifact Resolved; Blocked by GA4/BQ Source)
Scope:
- `docs/review/2026-03-07_backup-provider-health-workflow_checklist.md` 2-14 ~ 2-41
- `tool/ops/diagnose_backup_health_environment.sh`
- `tool/ops/run_backup_health_workflow_manual_gate.sh`
- `tool/ops/bootstrap_backup_health_repo_config.sh`
- `tool/ops/capture_backup_health_repo_state.sh`
- `tool/ops/generate_backup_health_unblock_action_items.sh`
- `tool/ops/run_backup_health_unblock_iteration.sh`

## 무엇을 발견했는가
1. 누락된 요구사항/기능
- 환경 진단에는 GA4 API/BQ metadata 상태는 있었지만, BigQuery Data Transfer 설정 존재 여부를 직접 보여주는 probe가 없었다.
- 수동 게이트/부트스트랩 스크립트는 dataset 미확정 상태에서 기본값(`analytics_<project>`)을 저장해 잘못된 repo variable을 고정할 위험이 있었다.

2. 에러 처리(예외 처리)
- auto-discover 경로에서 discovery JSON이 비어 있거나 `jq`가 없을 때 방어 로직이 충분히 명시되지 않았다.

3. 보안/로직 위험
- 잘못된 `BACKUP_HEALTH_BQ_DATASET` 저장은 schedule 실행에서 지속 실패/오탐을 유발할 수 있어 운영 리스크가 컸다.

4. 맥락 노트 규칙 준수 여부
- 문서 우선/체크리스트 동기화 규칙을 유지해야 하므로, 코드 변경과 동시에 checklist/release/readme/playbook를 함께 갱신해야 했다.

5. dispatch 직후 run-id 조회 레이스
- manual gate에서 dispatch는 성공했지만, 즉시 `gh run list` 조회 시 run id가 아직 반영되지 않아 실패하는 레이스가 재현됐다.

6. snapshot markdown recent-runs 보간 오류
- jq 문자열 이스케이프 오류로 `\(.databaseId)`가 그대로 출력되어 증적 가독성이 떨어졌다.

7. workflow failure 경로 artifact 누락
- main 기준 workflow 실행에서 health-check 실패 시 markdown/json 산출물이 생성되지 않아
  `upload-artifact` 단계에서 `No files were found...` 경고가 반복됐다.

## 무엇을 수정했는가
1. 환경 진단 강화
- `diagnose_backup_health_environment.sh`에 `bq ls --transfer_config` 기반 probe를 추가했다.
- 결과를 JSON/Markdown 출력에 포함하고, transfer config가 확인되면 `partial_ready` 판정 경로로 승격하도록 확장했다.

2. 수동 게이트 스크립트 하드닝
- `run_backup_health_workflow_manual_gate.sh`에서 dataset/location 미확정 시 기본값 강제 저장을 제거했다.
- `--auto-discover`, `--discover-locations` 옵션을 추가했다.
- `jq` 의존성 및 빈 discovery JSON 방어 처리 추가.
- dataset/location 값이 있을 때만 repo variable update / workflow input 전달.

3. bootstrap 스크립트 하드닝
- `bootstrap_backup_health_repo_config.sh`에서도 dataset 미확정 시 `BACKUP_HEALTH_BQ_DATASET`를 저장하지 않도록 동일 정책을 적용했다.

4. auto-discover 입력 경계 보강
- 부분 지정 입력(dataset만 지정, location만 지정) 시에도
  탐색 범위가 지정 입력을 벗어나지 않도록 discovery 인자를 고정했다.

5. 문서 동기화
- 체크리스트 2-14/2-15/2-16 완료 반영.
- release/readme/playbook에 v8 진단 및 스크립트 안전 정책을 반영.

6. 미지정 dataset 실행 경고 보강
- dataset을 현재 실행에서 넘기지 않을 때, repo 변수 `BACKUP_HEALTH_BQ_DATASET` 존재 여부를 조회해
  부재 시 fallback 리스크를 경고하도록 보강했다.

7. 필수 GCP secret 사전검증 보강
- 수동 게이트 스크립트에서 `GCP_SERVICE_ACCOUNT_KEY` 존재 여부를 실행 전에 검증하도록 추가했다.
- bootstrap 스크립트는 `--gcp-key-file` 미지정 시 secret 존재 확인 명령을 계획/실행 단계에서 노출하도록 보강했다.

8. GitHub repo 상태 스냅샷 자동화 추가
- 인증 이후 변수/시크릿/최근 워크플로우 실행 상태를 증적화하기 위해
  `capture_backup_health_repo_state.sh`를 추가했다.

9. action-items 자동 생성 추가
- `preflight_summary.json`의 `blockers`/`next_actions`를 기반으로
  운영자 실행 문서를 자동 생성하는 `generate_backup_health_unblock_action_items.sh`를 추가했다.
- macOS 기본 `bash`(3.2) 호환을 위해 `mapfile` 없이 구현하고
  markdown code fence(backtick) command-substitution 재발을 방지했다.

10. preflight 최신 재검증(2026-03-08)
- preflight를 재실행해 `blockers`/`next_actions` 분류가 최신 상태에서도
  동일하게 재현됨을 확인했다.

11. action-items 최신 preflight 기준 재생성
- `generate_backup_health_unblock_action_items.sh`를 2026-03-08 preflight summary로 재실행해
  운영자 실행 문서가 최신 blocker/action을 반영하도록 갱신했다.

12. manual gate 통합 래퍼 추가
- `run_backup_health_manual_gate_with_snapshots.sh`를 추가해
  수동 게이트 실행과 전/후 repo snapshot 증적 수집을 단일 커맨드로 고정했다.

13. unblock iteration 통합 실행 추가
- `run_backup_health_unblock_iteration.sh`를 추가해
  auth precheck/preflight/action-items 생성을 단일 실행으로 통합했다.
- 단계별 exit code/status/blockers/next_actions를 iteration summary로 고정 저장했다.

14. iteration manual-gate 연동 옵션 확장
- `run_backup_health_unblock_iteration.sh`에
  `--attempt-manual-gate-if-ready` 옵션을 추가해
  preflight가 ready일 때만 manual-gate 래퍼를 선택 실행하도록 확장했다.
- iteration summary에 `step_status.manual_gate`와 관련 artifact 필드를 추가해
  실행/스킵/실패 이유를 추적 가능하게 했다.

15. 권장 다음 실행 명령 자동 노출
- `generate_backup_health_unblock_action_items.sh`에
  iteration 재실행 권장 명령(수동게이트 연동 옵션 포함)을 자동 삽입하도록 확장했다.
- `run_backup_health_unblock_iteration.sh` summary에
  `recommended_rerun_command`(JSON) / `Recommended Next Command`(Markdown)를 추가했다.

16. 사용자 인증 반영 후 상태 재검증
- `gh` 인증이 활성화된 상태에서 iteration을 재실행해
  `github_auth_missing` blocker가 제거됐음을 확인했다.

17. workflow 기본 브랜치 배포 및 등록 확인
- PR #10을 통해 `.github/workflows/backup-provider-config-health.yml`를 main에 병합했다.
- `gh workflow list`에서 `Backup Provider Config Health` active 등록을 확인했다.

18. manual gate ref/run 추적 하드닝
- `run_backup_health_workflow_manual_gate.sh`에
  default-branch ref 해석, ref 존재 검증, dispatch URL 기반 run-id 추출,
  생성시각 필터+retry를 추가했다.
- `run_backup_health_manual_gate_with_snapshots.sh`는 ref 미지정 시 내부 default 해석을 사용하도록 정리했다.

19. snapshot recent-runs markdown 포맷 수정
- `capture_backup_health_repo_state.sh`의 jq 보간/이스케이프 오류를 수정해
  run id/status/url이 정상 렌더링되도록 보강했다.

20. health-check 실패 fallback 산출물 생성 + main 반영
- `check_backup_provider_config_health.sh`에 BigQuery 실패/무데이터 시에도
  markdown/json 증적 파일을 남기는 fallback 로직을 추가했다.
- PR #11로 main 반영 후 attempt8에서 artifact 업로드(`backup-provider-health-22823825361`)를 확인했다.

## 왜 그렇게 판단했는가
1. 누락 요구사항 방지
- 현재 차단 해소의 핵심은 "잘못된 설정을 추가하지 않으면서" 원인 신호를 더 정확히 수집하는 것이다.
- transfer-config probe는 GA4 export 단서 부재를 확인해 원인 분리를 명확히 해준다.

2. 예외 처리 강화
- 자동탐색 실패가 스크립트 비정상 종료로 번지지 않게 방어해야 운영 자동화에서 재시도 가능성을 유지할 수 있다.

3. 보안/로직 안정성
- 미확정 기본값 강제 저장은 오동작을 장기화한다. "값이 확정된 경우에만 저장" 정책이 안전하다.

4. 문서 정합성/추적성
- 이번 단계 목적은 차단 해소를 위한 진단/자동화 품질 향상이므로, 코드-체크리스트-릴리즈 문서를 한 번에 맞춰야 다음 실행자가 혼동하지 않는다.

## 검증 근거
- `bash -n tool/ops/diagnose_backup_health_environment.sh`
- `tool/ops/diagnose_backup_health_environment.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --markdown docs/review/2026-03-07_backup-provider-health_env-diagnosis.v8.md --json docs/review/2026-03-07_backup-provider-health_env-diagnosis.v8.json`
- `tool/ops/run_backup_health_unblock_preflight.sh --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --target-project life-app-prod-8b6e4 --prefix docs/review/2026-03-07_backup-provider-health_preflight`
- `bash -n tool/ops/run_backup_health_workflow_manual_gate.sh`
- `tool/ops/run_backup_health_workflow_manual_gate.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --auto-discover true` (인증 미구성 가드 확인)
- `bash -n tool/ops/bootstrap_backup_health_repo_config.sh`
- `tool/ops/bootstrap_backup_health_repo_config.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --print-only`
- `tool/ops/bootstrap_backup_health_repo_config.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dataset analytics_507768467 --location US --dry-run true --print-only`
- `tool/ops/bootstrap_backup_health_repo_config.sh --repo yong6210/Flutter_Project_1 --project life-app-prod-8b6e4 --dry-run true --print-only`
- `bash -n tool/ops/capture_backup_health_repo_state.sh`
- `tool/ops/capture_backup_health_repo_state.sh --repo yong6210/Flutter_Project_1 --json docs/review/2026-03-08_backup-provider-health_repo-state-snapshot.json --markdown docs/review/2026-03-08_backup-provider-health_repo-state-snapshot.md` (인증 미구성 가드 확인)
- `bash -n tool/ops/generate_backup_health_unblock_action_items.sh`
- `tool/ops/generate_backup_health_unblock_action_items.sh --summary-json docs/review/2026-03-08_backup-provider-health_preflight_summary.json --markdown docs/review/2026-03-08_backup-provider-health_unblock_action-items.md --repo yong6210/Flutter_Project_1 --preflight-prefix docs/review/2026-03-08_backup-provider-health_preflight`
- `bash -n tool/ops/run_backup_health_unblock_iteration.sh`
- `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/Flutter_Project_1 --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --date-tag 2026-03-08`
- `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/Flutter_Project_1 --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --date-tag 2026-03-08 --attempt-manual-gate-if-ready true`
- `gh pr view 10 --repo yong6210/LifeAppProject --json state,mergedAt,mergeCommit,url`
- `gh workflow list --repo yong6210/LifeAppProject`
- `bash -n tool/ops/run_backup_health_workflow_manual_gate.sh`
- `bash -n tool/ops/run_backup_health_manual_gate_with_snapshots.sh`
- `bash -n tool/ops/capture_backup_health_repo_state.sh`
- `tool/ops/run_backup_health_manual_gate_with_snapshots.sh --repo yong6210/LifeAppProject --project life-app-prod-8b6e4 --dry-run true --prefix docs/review/2026-03-09_backup-provider-health_manual-gate.attempt7`
- `bash tool/ops/run_backup_health_unblock_iteration.sh --repo yong6210/LifeAppProject --target-project life-app-prod-8b6e4 --projects life-app-dev,life-app-ed218,life-app-prod-8b6e4 --locations US,asia-northeast3 --date-tag 2026-03-09 --attempt-manual-gate-if-ready true`

## 남은 차단
1. GA4 BigQuery export 미연결 또는 비가시 (`ga4_bigquery_links_status=not_linked_or_unavailable`, `count=0`)
2. BigQuery source 미확정 (`bq_source_unresolved`, `cross_matched_projects=0`)
3. green manual gate 미완료 (`BACKUP_HEALTH_BQ_DATASET/BQ_LOCATION` 미확정)

## 다음 작업
1. GA4 property `507768467`에 대한 BigQuery export link를 확인/생성하고 대상 project/dataset/location을 확정.
2. `run_backup_health_unblock_preflight.sh`를 재실행해 `ga4_bigquery_export_not_linked`/`bq_source_unresolved` 해소 여부를 확인.
3. `run_backup_health_manual_gate_with_snapshots.sh`로 confirmed dataset/location 기준 green run을 재검증.
