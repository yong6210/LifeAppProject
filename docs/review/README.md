# Review Workspace Index

`docs/review/`는 날짜 기반 실행 문서를 저장하는 공간입니다.
상시 기준 문서(SSOT)는 `docs/` 루트 문서를 우선합니다.

## 현재 기획 작업 (2026-09-18)

- [iPhone 설치 준비·개발용 릴리스 빌드 수정](2026-09-19_ios_device_preparation.md): dev Firebase 설정 보완, Xcode 26.6 설치·계정 로그인·기본 도구 전환, 새 도구의 ARM64 서명 전 빌드 통과. 실기기 연결·서명·설치는 남음.

- [일지 상세창 검사 복구](2026-09-19_journal_detail_check.md): 기존 비활성 검사를 복구해 전체 512개 통과·건너뛰기 0개, 정적 분석 통과. 제품 코드 변경 없이 APK 360930 유지.

- [전체 회귀·iOS 연결 재확인](2026-09-19_regression_pass.md): 전체 511개 통과·기존 비활성 1개, iOS 하루→취침→아침 시나리오와 일반 앱 실행 통과. APK 360930 유지.

- [일정 날짜 선택·자정 넘김](2026-09-19_schedule_dates.md): 시작·종료 날짜/시각 직접 선택, 잘못된 순서 저장 차단, 관련 검사 24개, 최신 APK 360930.

- [일정 저장 대기 보호](2026-09-19_schedule_save.md): 중복 제출·편집창 닫기 차단, 실패 후 초안·재시도, 관련 검사 20개, 당시 APK 360929.

- [홈·더 보기 진입 통일](2026-09-19_main_entries.md): 공부 구성·취침 계획·직접 운동 연결, 관련 검사 38개, 당시 APK 360928.

- [종료 알림 전달 경로 통합](2026-09-19_single_timer_alert.md): OS 예약 알림 유지·별도 즉시 알림 제거, 관련 검사 82개, 당시 APK 360927.

- [완료 알림 즉시 취소 오류 수정](2026-09-19_notification_delivery.md): 실행 정리 후 완료 알림 표시, 권한 거부·화면 꺼짐 검사, 당시 APK 360926.

- [통계 추이 무한 로딩 수정](2026-09-19_stats_trend.md): 일·주·월 조회 결과 유지, 한·영 회귀 검사 6개, 당시 확인용 APK 360924.

- [Android 릴리스 모드·업데이트 알림 복원 오류 수정](2026-09-19_release_preview.md): R8 타입 보존, 약 72 MiB 확인용 APK 360923, 기존 기록·예약 알림 보존 검사.

- [첫 사용 안내·운동 시간 표시 수정](2026-09-19_first_use_clarity.md): 동기화·전체 백업 오해를 줄인 실제 저장 안내, 타이머 예시 설명, 단위·범위 줄바꿈과 최신 APK 360921.

- [최신 하루 흐름 Android 확인용 앱](2026-09-19_daily_preview.md): 공부·하루·취침·식사·직접 운동·홈 실행 복귀를 포함한 고정 APK, 전체 자동 검사와 [짧은 사용 확인표](../strategy/2026-09_daily_flow_observation.md).

- [홈에서 현재 실행으로 직접 복귀](2026-09-19_home_execution.md): 진행 중·일시정지·복원/저장 상태 표시, 공부·운동 실행 화면 직접 열기.

- [직접 정하는 운동 타이머·수행 자기 보고](2026-09-19_personal_workout.md): 운동 이름·전체 시간, 타이머와 분리된 수행 결과, 수정·삭제.

- [운동 시작 진입·기존 실행 보존](2026-09-19_workout_entry.md): 일시정지한 공부 보존, 중복 시작 방지, 시작 후 실제 타이머 연결과 작은 화면 수정.

- [식사 직접 기록·최근 기록 재사용](2026-09-19_meal_records.md): 음식·분량 메모·먹은 시각, 새 초안 재사용과 실제 저장 구분, 수정·삭제와 로컬 저장.

- [하루→취침→아침 전체 흐름 점검](2026-09-19_day_sleep_journey.md): 새 설치의 첫 일정 진입 오류·저장 버튼 레이아웃 수정, 기존 공부 보존과 취침/아침 기록 연결 검사, 실기기·지인 진행표.

- [아침의 선택적 수면 자기 보고](2026-09-19_sleep_self_report.md): 날짜·시각 또는 미확인, 저장·수정·삭제, 계획/소리/실제 수면의 구분과 작은 화면 검사.

- [취침 소리 재생·정지·자동 종료](2026-09-19_bedtime_sound.md): 빗소리 한 개, 15/30/60분, 고정 종료시각과 명시적 재개, Android/iOS 가상기기 오디오 검사.

- [하루 흐름·취침 계획 첫 연결](2026-09-19_day_bedtime_connection.md): 남은 일정·취침 겹침, 명시적 기상 날짜, 늦은 밤 계산, 계획 저장·재진입. 이번 범위 종료 조건과 다음 음원 묶음 구분.

- [공부 방해 알림 안내](2026-09-19_focus_environment_help.md): 선택적 OS 설정 안내, 자동 방해금지 권한 팝업 제거, 타이머/입력 보존.

- [공부 복귀·완료·다음 실행 통합 검사](2026-09-19_study_native_journey.md): 전용 가상기기에서 실제 앱·플러그인·DB·시계로 실행 분리 확인. 실기기 관찰과 구분.

- [공부 실행 종료 화면](2026-09-19_study_finish_screen.md): 마지막 구간·휴식 종료와 새 준비 구분, 저장 성공 후 완료 표시.

- [중단한 공부의 직접 복귀](2026-09-19_study_resume_entry.md): 복원 대기 후 기존 타이머 바로 열기, 새 구성과 구분, 최근 구성 오류와 실행 복귀 분리.

- [공부 종료 시각의 정지·복귀 기록](2026-09-19_study_deadline_pause.md): 주기 갱신 전 일시정지 시 기록 누락 방지, 정지된 0초 구간의 종료 시각 보존.

- [백업 파일 저장·시스템 선택](2026-09-19_backup_file_handoff.md): Android 확장자 오류 수정, 로컬 파일 저장 기본화, 저장 확인 후 성공 기록, 실제 선택기로 합성 백업 복구.

- [실행 중 삭제·프로세스 재시작과 오디오 수정](2026-09-19_process_deletion_and_audio.md): 반복 배경음이 타이머 시작을 막는 문제 수정, OS 프로세스 전환과 v2 복구 검사, 최신 관찰 안내.

- [로컬 기록 삭제·실패 재시도](2026-09-19_local_data_deletion.md): 다음 완전 재실행에서 앱 소유 DB·설정·파일·키·위젯 값을 정리하고 검증. 외부 백업·온라인 계정 제외.
- [서버 없는 DB 백업 이동](2026-09-19_portable_backup.md): 별도 복구 코드로 Android→iOS 이동 검증, 백업 범위와 사용자 보관 조건.

- [N3d 첫 관찰 실행 카드](../strategy/2026-09_lifebuddy_first_observation_runbook.md): 안내/측정 불일치 교정과 Android APK 식별. 코드 변경·실기기/사용자 검사 미실시.

- [N3c 홈 표현·공부 진입·기존 타이머 보존](2026-09-19_home_entry_n3c.md): 임의 목표/성공확률 제거, 기록 상태 구분과 진입 보호.

- [N3b 전체 앱 진입·네이티브 실행 복구](2026-09-19_full_app_entry_n3b.md): 홈 본문 소실, iOS 초기화, Android 시작 충돌, 설정 저장 수명과 위젯 클래스 조회 수정.

- [N3a 관찰용 공부 경로·가상 기기 검사](2026-09-19_study_observation_n3a.md): 간단한 실행/복귀·휴식 종료·복구 진입, 실제 테마 가독성 수정과 검증 경계.

- [N2b 자연 종료 결과·버디 반응](2026-09-19_natural_focus_result_n2b.md): 최근 집중 DB 기록의 선택 보고·수정·재시도, 할 일 복원과 중립 응답.

- [N2a 집중 구간 중간 종료](2026-09-18_focus_finish_n2a.md): 정지 제외 경과·선택 보고·재시도와 남은 N2 범위.

- [N1 공부 구성 선택·재사용 연결](2026-09-18_next_action_n1.md): 내부 검토용 작동 흐름과 검사 결과.

- [제품 의미·권한 정리와 다음 단계](2026-09-18_product_semantics_and_next_stage.md): 이번 코드 수정, 검사 결과, N1~N4 계획 교정과 미완료 범위.

- [프로젝트 진단](2026-09-18_project_assessment_and_planning.md)
- [기획 후 Flutter 기준선 재점검](2026-09-18_build_baseline_recheck.md) — 현재 환경의 분석/테스트·플랫폼 빌드 결과
- [A01 첫 수정 묶음](2026-09-18_build_repair.md) — SDK/JDK 통일, Android 의존성·기존 검사 복구
- [타이머 기록·캐릭터 저장소 복구](2026-09-18_timer_recording_and_buddy_storage.md) — 일시정지/복원 기록, DB 호환성, 저장 후 재개방 검증
- [기록 재시도·자정 집계 복구](2026-09-18_session_dedup_and_midnight.md): 실행 ID 재처리, 날짜별 시간·삭제 정합성과 최신 검사 결과.
- [알림 전달·실패 상태 복구 / A02 점검](2026-09-18_alarm_delivery_and_failure_states.md): 예약·취소 상태와 Android 설정 복구, 독립 기상 알람의 구현 경계와 기기 검증표.
- [진행·경쟁력·위험 재검토](2026-09-18_product_progress_and_competitiveness_audit.md): 기술 복구와 제품 검증의 차이, 경쟁 기능 대조, 우선순위 교정 권고.
- [제품 기획서](../product_features.md) — Draft v2, 아침부터 기상까지 생활 관리
- [실행 백로그](../strategy/2026-09_lifebuddy_delivery_plan.md) — 기반 복구와 N1 내부 흐름 구현, 고객 검증 미실시

아래 2026-03 트랙은 당시 작업 이력이며 현재 출시 준비 완료를 뜻하지 않습니다.

## 사용 목적

- 특정 작업 트랙의 진단/계획/체크리스트/결과 보고 기록
- 시행착오와 결정 근거를 시간순으로 보존

## 구조 규칙

- 단일 문서 트랙: `YYYY-MM-DD_<topic>.md`
- 다중 문서 트랙: `YYYY-MM-DD_<topic>/00_...md` 방식
- 체크리스트는 가능하면 `<topic>_checklist.md`로 분리

## 현재 트랙(2026-03-10 기준)

- `2026-03-04_spaghetti-ui_*`
  - 대형 화면 분리/리팩토링 진단 및 계획
  - 통합 변경 이력/리스크 문서:
    `2026-03-04_spaghetti-ui_update_log.md`
  - 최종 Self-Check/전문가 리뷰:
    `2026-03-04_spaghetti-ui_self-check-report.md`
- `2026-03-10_ui-productization-refactor_status.md`
  - 제품형 UI 정리 + 공통 프리미티브 도입 + 대형 화면 구조 분해의 최신 상태 보고서
  - 디자인 규칙, 화면 적용 범위, 검증 상태, 잔여 백로그를 한 문서에서 추적
- `2026-03-10_ui-productization-refactor_checklist.md`
  - UI productization 트랙의 완료/대기 항목 체크리스트
- `2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
  - 모바일 실기기/시뮬레이터 기준 화면 검수 템플릿
- `2026-03-04_us-mvp*`
  - 미국 대응형 MVP 범위/정책/권한/백로그 문서화
- `2026-03-04_community_rewards_checklist.md`
  - 커뮤니티 보상/프리미엄 경로 정리 진행 현황
- `2026-03-04_server-reward-validation_*`
  - 서버측 보상 검증 트랙(맥락/계획/체크리스트)
- `2026-03-04_reward-analytics_*`
  - 보상 analytics 정합성 점검 및 통합 테스트 강화
- `2026-03-04_document_curation.md`
  - 문서 추가 내용 채택/제외 근거 정리
- `2026-03-07_reward-rollout-guardrails_*`
  - 보상 원격 경로 롤아웃 가드레일(플래그/fallback 만료) 반영
- `2026-03-07_reward-analytics-remote-integration_*`
  - analytics 원격 경로 통합 및 이벤트 중복 방지 검증
- `2026-03-07_member-subcollection-*`
  - 멤버 서브컬렉션 마이그레이션/백필 운영 가이드 및 증적
    (현재 archived reference 문서 포함)
- `2026-03-07_legacy-members-array-removal_*`
  - 레거시 `members` array 의존 제거 및 회귀 점검
- `2026-03-07_legacy-warning-observation_checklist.md`
  - `onCommunityChallengeWrite` warning 로그 관측/안정화 윈도우 추적
    (Completed, Closed)
- `2026-03-07_localization-normalization_checklist.md`
  - 저널/타이머/운동/백업 로컬라이징 + 값 정규화 완료 증적
- `2026-03-07_backup-provider-options_remote-config_contract.md`
  - backup provider 원격 설정 스키마/롤백/배포 계약
- `2026-03-07_backup-provider-options_staging-template.json`
  - 스테이징/운영 적용용 기본 payload 템플릿
- `2026-03-07_backup-provider-options_rollback-template.json`
  - 롤백(`null`) 검증/리허설용 payload 템플릿
- `2026-03-07_backup-provider-options_observability.md`
  - backup provider 원격 설정 이벤트 대시보드/알람 기준
- `2026-03-07_backup-provider-options_dashboard-runbook.md`
  - 도구별 대시보드 생성 절차 + 오너/채널/에스컬레이션
- `2026-03-07_backup-provider-options_bigquery-metrics.sql`
  - 24h 관측 지표 산출 SQL 템플릿
- `2026-03-07_backup-provider-options_ops-handoff-template.md`
  - 실채널/실오너/증적 링크 주입용 운영 반영 시트
- `2026-03-07_backup-provider-options_ga4-export-verification-checklist.md`
  - GA4 -> BigQuery export 연결/검증 체크리스트
- `2026-03-07_backup-provider-options_remote-config-snapshot-report.md`
  - 환경별 remote_config snapshot/계약 검증 이력(참고용, historical)
- `2026-03-07_backup-provider-options_release-gate_*`
  - release readiness 14번용 snapshot/계약 검증 산출물(요약 + 프로젝트별 보고서)
- `2026-03-07_backup-provider-health-workflow_checklist.md`
  - backup health workflow(Release Readiness 13번) 실행/차단 근거
- `2026-03-07_backup-provider-health_bq-cross-discovery*.json`
  - backup health-check용 BigQuery dataset/location 교차 프로젝트 탐색 결과
- `2026-03-07_backup-provider-health_bq-cross-discovery.project-number-candidates.json`
  - `analytics_<projectNumber>` 후보를 강제 주입한 교차 프로젝트 탐색 결과
- `2026-03-07_backup-provider-health_bq-discovery.with-propertyid-heuristic.json`
  - `analytics_<propertyId>` 후보 자동 주입(analyticsDetails 기반) 탐색 결과
- `2026-03-07_backup-provider-health_bq-enumeration-*.{json,md}`
  - 프로젝트/데이터셋 전수 열거 기반 `events_*` 존재 여부 탐색 결과
- `2026-03-07_backup-provider-health_bq-source.projnum-prod.json`
  - prod 대상 `analytics_<projectNumber>` 단일 후보 탐색 상세 오류 증적
- `2026-03-07_backup-provider-health_env-diagnosis.v2.{json,md}`
- `2026-03-07_backup-provider-health_env-diagnosis.v3.{json,md}`
- `2026-03-07_backup-provider-health_env-diagnosis.v4.{json,md}`
- `2026-03-07_backup-provider-health_env-diagnosis.v5.{json,md}`
- `2026-03-07_backup-provider-health_env-diagnosis.v6.{json,md}`
- `2026-03-07_backup-provider-health_env-diagnosis.v7.{json,md}`
- `2026-03-07_backup-provider-health_env-diagnosis.v8.{json,md}`
  - 통합 환경 진단 보고서(cross/enumeration/analytics scope + GA4 BigQueryLinks probe + BQ transfer-config probe + GitHub auth 상태)
- `2026-03-07_backup-provider-health_measurement-ids.{json,md}`
  - Firebase 웹앱 measurementId/projectNumber + analyticsPropertyId 수집 리포트
- `2026-03-07_backup-provider-health_preflight_bq-cross.dataset-candidates.json`
  - preflight 자동 후보군(projectNumber + propertyId) 기반 교차 탐색 결과
- `2026-03-07_backup-provider-health_preflight_*`
  - 차단 해소 preflight 통합 실행 산출물(measurement/diagnosis/cross/summary)
  - summary에 `blockers`/`next_actions` 포함
- `2026-03-07_backup-provider-health-workflow_bootstrap-printonly.txt`
  - `gh` 인증 후 적용할 repo 변수/시크릿 명령 초안
- `2026-03-07_backup-provider-health_unblock-playbook.md`
  - GitHub 인증 + dataset 확정 + workflow 수동 게이트 재개 절차
- `2026-03-08_backup-provider-health_unblock_action-items.md`
  - 최신 preflight summary 기준 운영자 실행 항목(명령 단위) 자동 생성 문서
- `2026-03-08_backup-provider-health_unblock-iteration_summary.{json,md}`
  - auth precheck/preflight/action-items 단일 실행 결과 요약
- `2026-03-09_backup-provider-health_preflight_*`
  - 인증 반영 이후 최신 차단 상태 재검증 산출물(measurement/diagnosis/cross/summary)
- `2026-03-09_backup-provider-health_unblock_action-items.md`
  - 2026-03-09 preflight summary 기준 운영자 실행 항목(최신)
- `2026-03-09_backup-provider-health_unblock-iteration_summary.{json,md}`
  - 2026-03-09 iteration 결과 요약(`recommended_rerun_command` 포함)
- `2026-03-09_backup-provider-health_ga4-bigquery-link-evidence.md`
  - GA4 property/data stream/BigQueryLinks 빈 응답 기준 현재 root cause 증적
- `2026-03-09_backup-provider-health_manual-gate.attempt7_*`
  - workflow publish 이후 manual gate 재검증(dispatch/run 추적 + before/after snapshot + 로그)
- `2026-03-09_backup-provider-health_manual-gate.attempt8_*`
  - failure fallback main 반영(PR #11) 이후 artifact 업로드 재검증 증적
- `2026-03-08_backup-provider-health_script-hardening_self-check-report.md`
  - v8 진단/게이트 스크립트 하드닝(2-14~2-33) 셀프체크 보고서

## 연계 자동화 아티팩트

- `tool/ops/check_backup_provider_config_health.sh`
  - BigQuery 기반 지표 평가 + Slack 알림 + markdown/json 증적 출력
- `tool/ops/discover_backup_health_bq_source.sh`
  - backup health-check용 BigQuery dataset/location 후보 탐색 스크립트
    (projectId/projectNumber + analyticsPropertyId heuristic)
- `tool/ops/discover_backup_health_bq_cross_project.sh`
  - 접근 가능한 다중 GCP 프로젝트에서 backup health-check용 소스 교차 탐색
- `tool/ops/collect_firebase_measurement_ids.sh`
  - Firebase WEB 앱 measurementId/projectNumber + analyticsPropertyId 자동 수집 스크립트
- `tool/ops/run_backup_health_unblock_preflight.sh`
  - measurement/diagnosis/cross 탐색을 묶어 차단 상태를 단일 summary로 생성
    (dataset 후보군: analytics_<projectNumber>/<propertyId>)
- `tool/ops/generate_backup_health_unblock_action_items.sh`
  - preflight summary(`blockers`/`next_actions`) 기반 운영자 실행 문서(action-items) 자동 생성
- `tool/ops/discover_backup_health_bq_by_enumeration.sh`
  - 접근 가능한 다중 GCP 프로젝트에서 dataset 전수 열거 기반 events_* 테이블 탐색
- `tool/ops/diagnose_backup_health_environment.sh`
  - 계정/권한/스코프(tokeninfo 포함)/교차탐색 + GA4 BigQueryLinks + BQ transfer-config를 한 번에 수집하는 환경 진단 스크립트
- `tool/ops/bootstrap_backup_health_repo_config.sh`
  - GitHub repo 변수/시크릿(`BACKUP_HEALTH_*`) 부트스트랩 스크립트
    (`gh auth login` 또는 `GH_TOKEN/GITHUB_TOKEN` 인증 지원, dataset 미확정 시 변수 강제 저장 방지, 지정 입력 기준 auto-discover 범위 고정, dataset 미지정 시 repo 변수 존재 경고)
- `tool/ops/run_backup_health_workflow_manual_gate.sh`
  - backup health workflow 수동 게이트(변수/시크릿 + workflow_dispatch + run 조회) 자동화
    (`gh auth login` 또는 `GH_TOKEN/GITHUB_TOKEN` 인증 지원, dataset/location auto-discover 옵션 지원, dataset 미확정 시 변수 강제 저장 방지, 지정 입력 기준 auto-discover 범위 고정, dataset 미지정 시 repo 변수 존재 경고, repo default branch ref 자동 해석, dispatch URL 기반 run-id 추적/재시도)
- `tool/ops/capture_backup_health_repo_state.sh`
  - GitHub repo 변수/시크릿/최근 run 상태를 JSON/Markdown 증적으로 수집하는 스냅샷 스크립트
    (필수 항목 존재 여부: `BACKUP_HEALTH_*`, `GCP_SERVICE_ACCOUNT_KEY`)
- `tool/ops/run_backup_health_manual_gate_with_snapshots.sh`
  - manual gate 실행 전/후 repo 상태 스냅샷 + 실행 로그를 한 번에 수집하는 통합 래퍼
- `tool/ops/run_backup_health_unblock_iteration.sh`
  - auth precheck/preflight/action-items 생성을 단일 실행으로 묶는 통합 래퍼
- `tool/ops/validate_backup_provider_options_contract.sh`
  - backup provider remote config payload/rollback 계약 검증 스크립트
- `tool/ops/fetch_backup_provider_options_snapshot.sh`
  - Firestore `remote_config/app`에서 `backup_provider_options` snapshot/validator 입력 추출
- `tool/ops/run_backup_provider_snapshot_validation_matrix.sh`
  - 다중 프로젝트 snapshot + 계약 검증 + summary 리포트 자동 실행
- `tool/ops/apply_backup_provider_options_remote_config.sh`
  - Firestore `remote_config/app.backup_provider_options` payload/rollback 적용 스크립트
- `.github/workflows/backup-provider-config-health.yml`
  - health-check 스크립트의 정기/수동 실행 워크플로우(artifact 업로드 포함)

## 운영 원칙

1. 실행 전에 계획 문서 생성
2. 단계 종료 시 체크리스트 상태 갱신
3. 완료 후 남은 백로그를 다음 트랙으로 승계
4. SSOT 변경이 있으면 관련 리뷰 문서에서 링크 업데이트
