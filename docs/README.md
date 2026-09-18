# Documentation Hub

이 문서는 `life_app` 문서의 단일 진입점입니다.
목표는 "어디에 무엇을 써야 하는지"를 고정해서 문서가 흩어지지 않게 하는 것입니다.

## 현재 재기획 기준 (2026-09-19)

- [로컬 기본값·서비스 교체 첫 구현](review/2026-09-19_local_service_boundaries.md): 공부 추천의 비동기 교체·실패 대체, 원격 설정/결제 기본 비활성화와 검증 범위.

- [로컬 우선 서비스 확장 계약](strategy/2026-09_lifebuddy_service_extension_contract.md): AI·식단·지도 공급자 교체 경계, 저장 호환성, 비활성 시 호출 없음, 실패·늦은 응답 처리의 완료 조건. 설계 기준이며 전 영역 구현 완료는 아님.

- [수익 전 운영비 점검](review/2026-09-19_low_cost_baseline.md): 로컬 우선 기준, 실제 결제 연결·배포 함수 확인, 자동 실행 축소와 남은 전환 작업.

- [첫 관찰 실행 카드 — N3d](strategy/2026-09_lifebuddy_first_observation_runbook.md): 실제 APK 식별, 실기기 확인표, 안내문과 A/B 비교 절차 정리. 실제 관찰은 미실시.

- [N3c 홈 표현·진입 보호](review/2026-09-19_home_entry_n3c.md): 공부 구성 진입 통일, 저장된 시간 표시와 기존 실행 보존.

- [N3b 전체 앱 진입·네이티브 실행 복구](review/2026-09-19_full_app_entry_n3b.md): 홈 본문 소실, iOS 초기화, Android 시작 충돌, 설정 저장 수명과 위젯 클래스 조회 수정.

- [N3a 관찰용 공부 경로·가상 기기 검사](review/2026-09-19_study_observation_n3a.md): 간단한 실행/복귀·휴식 종료·복구 진입, 실제 테마 가독성 수정과 검증 경계.

- [N2b 자연 종료 결과·버디 반응](review/2026-09-19_natural_focus_result_n2b.md): 최근 집중 DB 기록의 선택 보고·수정·재시도, 할 일 복원과 중립 응답.

- [N2a 집중 구간 중간 종료](review/2026-09-18_focus_finish_n2a.md): 정지 제외 경과·선택 보고·재시도와 남은 N2 범위.

- [N1 공부 구성 선택·재사용 연결](review/2026-09-18_next_action_n1.md): 실제 홈→조건/후보→최근 구성→타이머 준비와 사용자 검증의 경계.

- [제품 의미·권한 정리 결과](review/2026-09-18_product_semantics_and_next_stage.md): 버디·소리 리포트·기본 홈·녹음 선택 수정과 검사 결과.

- [위험 대응·다음 제품 단계](strategy/2026-09_lifebuddy_next_stage.md): 지금 고친 의미/권한 문제와 N1~N4 핵심 흐름, 관찰·확장·유료화 판단 기준.

- [제품 기획서](product_features.md): 합의된 ‘상황에 맞는 다음 행동 추천→캐릭터와 실행’ 방향, 첫 사용 흐름 초안(4절), 남은 결정(16절).
- [루틴 입력·추천·실행 명세](strategy/2026-09_lifebuddy_routine_rules.md): 영역별 입력·시간·후보 선택·실행/기록 구분·예외와 대표 사례.
- [식사 영역 기획](strategy/2026-09_lifebuddy_meal_spec.md): 메뉴 선택/섭취 기록/사진 확인/영양 합계·수정, 클릭 시안과 단계별 제공 범위 초안.
- [운동·야외 활동 기획](strategy/2026-09_lifebuddy_activity_spec.md): 실내 루틴 선택·실행·시간 변경·중단 기록과 실제 코스 데이터 조건, 클릭 시안.
- [수면·기상 기획](strategy/2026-09_lifebuddy_sleep_spec.md): 취침 계획 충돌, 소리와 알람 분리, 플랫폼별 예약 상태, 아침 자기 보고와 클릭 시안.
- [하루 통합·첫 구현 범위](strategy/2026-09_lifebuddy_day_spec.md): 오늘 카드, 고정 일정 보호, 변경 미리보기·적용·되돌리기, 단계별 검증 범위.
- [첫 사용자·검증 버전 계획](strategy/2026-09_lifebuddy_validation_pilot.md): 문제 인터뷰 준비물, 목록형/추천형 비교와 작동 버전 범위. 공부 V0 클릭 시안 제작·브라우저 확인 완료(11절), 실제 사용자 관찰 미실시.
- [첫 관찰 세션 진행표](strategy/2026-09_lifebuddy_validation_session.md): 20~25분 진행 대본, 문제별 시안 선택, 비교 가능한 범위, 빈 기록지와 결과별 개발 판단.
- [실행 계획](strategy/2026-09_lifebuddy_delivery_plan.md): 기술 검증, A01~A16 백로그, 단계별 완료 조건.
- [프로젝트 진단](review/2026-09-18_project_assessment_and_planning.md): 현재 코드와 검사 근거.
- [Flutter 기준선 재점검](review/2026-09-18_build_baseline_recheck.md): 수정 전 분석/테스트·플랫폼 빌드 결과와 첫 수정 순서.
- [A01 첫 수정 묶음](review/2026-09-18_build_repair.md): SDK/JDK 통일, 테스트·Android 의존성 복구와 최신 검증 결과.
- [타이머 기록·캐릭터 저장소 복구](review/2026-09-18_timer_recording_and_buddy_storage.md): 실행시간·복원·기존 DB 호환성 검증과 남은 저장 신뢰성 과제.
- [기록 재시도·자정 집계 복구](review/2026-09-18_session_dedup_and_midnight.md): 실행 ID 재처리, 날짜별 시간·삭제 정합성과 최신 검사 결과.
- [알림 전달·실패 상태 복구 / A02 점검](review/2026-09-18_alarm_delivery_and_failure_states.md): 예약·취소 상태와 Android 설정 복구, 독립 기상 알람의 구현 경계와 기기 검증표.
- [진행·경쟁력·위험 재검토](review/2026-09-18_product_progress_and_competitiveness_audit.md): 기술 복구와 제품 검증의 차이, 경쟁 기능 대조, 우선순위 교정 권고.
- [공개 사용자 사례 조사](review/2026-09-18_public_user_evidence.md): 공개 글 18건의 경험·반대 사례·기획 시사점. 인터뷰 인원이나 시장 수요 통계와 구분.

제품 방향은 사용자와 합의했으며 세부 화면·추천 규칙·출시 범위는 Draft입니다. 구현·시장 검증 완료를 뜻하지 않습니다. 학생 우선·저녁 한정 출시안은 채택하지 않았습니다. 2026-03 전략 문서, 집중 앱으로 좁혔던 Draft v1, 이후 대안 비교·초기 검증안은 과거 참고용으로 보존하며 현재 기준은 제품 기획서입니다. 집중안의 작업량 추정은 새 범위에 적용하지 않습니다.

## 1) 폴더 체계

- `docs/README.md`
  - 문서 허브(현재 파일), 문서 작성/갱신 규칙
- `docs/product_features.md`
  - 제품 기능 로드맵의 단일 출처(SSOT)
- `docs/design_review.md`
  - 화면/UI 진단 및 리디자인 리뷰 노트
- `docs/community_challenges.md`
  - 커뮤니티 기능/보상 정책의 기준 문서
- `docs/privacy_sleep_sound.md`
  - 수면 사운드 분석 데이터/프라이버시 문서
- `docs/release_readiness.md`
  - 빌드/배포 준비 체크리스트
- `docs/strategy/`
  - 중기 방향 문서(제품+디자인 통합 방향서)
- `docs/review/`
  - 날짜 기반 워크스트림 산출물/체크리스트/진단 보고

## 2) 단일 출처(SSOT) 매핑

- 기능 우선순위/범위: `docs/product_features.md`
- 커뮤니티 보상 정책: `docs/community_challenges.md`
- 디자인 문제점/개선 포인트: `docs/design_review.md`
- 민감 데이터/권한/보관 정책: `docs/privacy_sleep_sound.md`
- 릴리즈 절차: `docs/release_readiness.md`
- 제품·화면·동작 정책: `docs/product_features.md`
- 루틴 추천·실행 상세 규칙: `docs/strategy/2026-09_lifebuddy_routine_rules.md` (제품 기획서의 방향·정책을 구체화)
- 식사 영역의 입력·상태·영양 계산·사진 확인 세부 명세: `docs/strategy/2026-09_lifebuddy_meal_spec.md` (공통 규칙에 연결)
- 첫 사용자·실험 운영/판단: `docs/strategy/2026-09_lifebuddy_validation_pilot.md` (이전 initial_validation 문서는 참고 기록)
- 실행 백로그·마일스톤: `docs/strategy/2026-09_lifebuddy_delivery_plan.md`
- 이전 제품·디자인 전략/카피: `docs/strategy/2026-03_*.md` (Archived, 참고용)

같은 주제를 여러 문서에 중복 정의하지 않습니다.
중복이 필요하면 "정의"가 아니라 링크만 남깁니다.

## 3) 문서 네이밍 규칙

- 상시 기준 문서:
  - 파일명은 소문자 스네이크 케이스 (`product_features.md`)
- 날짜형 워크스트림 문서:
  - `YYYY-MM-DD_<topic>.md`
- 대형 워크스트림(다중 문서):
  - 폴더 `YYYY-MM-DD_<topic>/`
  - 내부 문서 `00_`, `01_` 순번 접두어 사용

## 4) 문서 헤더 권장 포맷

모든 신규 문서 상단에 아래 4개 항목을 권장합니다.

- `Status`: Draft / Active / Archived
- `Owner`: Product / Design / Engineering
- `Last Updated`: YYYY-MM-DD
- `Related`: 관련 SSOT 문서 경로

## 5) 업데이트 절차

1. 먼저 SSOT 문서를 갱신
2. 해당 워크스트림 체크리스트(`docs/review/*_checklist.md`) 반영
3. 영향 있는 경우 관련 정책 문서 동시 갱신
4. PR/커밋 메시지에 "수정 문서 + 이유 + 다음 액션" 3요소 명시

## 6) 금지 규칙

- 근거 없는 새 문서 생성 금지
- 같은 정책을 두 문서에 서로 다르게 서술하는 것 금지
- 완료/대기 상태를 코드와 다르게 표기하는 것 금지

## 7) 빠른 시작

- 미출시·1인 개발 기준 현황 진단과 첫 출시 방향을 논의하려면:
  - `docs/review/2026-09-18_project_assessment_and_planning.md` (Draft, 2026-09-18 로컬 검증 포함)
- 현재 제품·화면·상태·이벤트·카피 기준을 보려면:
  - `docs/product_features.md`
- 개발 순서와 완료 기준을 보려면:
  - `docs/strategy/2026-09_lifebuddy_delivery_plan.md`
- 과거 제품 방향과 카피를 참고하려면:
  - `docs/strategy/2026-03_*.md` (Archived)
- 최신 UI 리팩터링 상태를 보려면:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
- UI 리팩터링 체크리스트를 보려면:
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
- 모바일 시각 QA 템플릿을 보려면:
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
- 현재 기능 로드맵을 보려면:
  - `docs/product_features.md`
- 최신 실행 워크스트림을 보려면:
  - `docs/review/README.md`
