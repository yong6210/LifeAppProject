# Documentation Hub

이 문서는 `life_app` 문서의 단일 진입점입니다.
목표는 "어디에 무엇을 써야 하는지"를 고정해서 문서가 흩어지지 않게 하는 것입니다.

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
- 실행 방향(제품+디자인): `docs/strategy/2026-03_product_design_direction.md`
- 기획+디자인 실행 블루프린트: `docs/strategy/2026-03_routine_planning_design_blueprint.md`
- 라이프버디 중심 마스터 전략: `docs/strategy/2026-03_lifebuddy_routine_master_strategy.md`
- 라이프버디 루틴 상세 기획서: `docs/strategy/2026-03_lifebuddy_routine_detailed_spec.md`
- 라이프버디 루틴 와이어프레임 텍스트 스펙: `docs/strategy/2026-03_lifebuddy_routine_wireframe_text_spec.md`
- 라이프버디 홈 카피 덱(ko/en): `docs/strategy/2026-03_lifebuddy_home_copy_ko_en.md`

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

- 제품/디자인 방향부터 보려면:
  - `docs/strategy/2026-03_product_design_direction.md`
- 기획/디자인 실행 기준을 바로 보려면:
  - `docs/strategy/2026-03_routine_planning_design_blueprint.md`
- 최종 전략(제품+디자인+성장)을 보려면:
  - `docs/strategy/2026-03_lifebuddy_routine_master_strategy.md`
- 화면/상태/이벤트까지 포함한 상세 기획서를 보려면:
  - `docs/strategy/2026-03_lifebuddy_routine_detailed_spec.md`
- 화면 블록 구조(와이어프레임 텍스트)를 보려면:
  - `docs/strategy/2026-03_lifebuddy_routine_wireframe_text_spec.md`
- Home/LifeBuddy 화면 문구(ko/en)를 보려면:
  - `docs/strategy/2026-03_lifebuddy_home_copy_ko_en.md`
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
