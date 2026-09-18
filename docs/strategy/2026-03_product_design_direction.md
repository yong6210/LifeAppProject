# Product + Design Direction (2026-03)

> 2026-09-18: 당시 기획 원문을 보존합니다. 현재 재기획 기준은 [제품 기획서](../product_features.md)와 [실행 계획](2026-09_lifebuddy_delivery_plan.md)입니다. 아래 범위·수치·화면 구성은 새 구현에 자동 적용하지 않습니다.

- Status: Archived — 2026-09 재기획 이전 참고
- Owner: Product / Design / Engineering
- Last Updated: 2026-03-04
- Related:
  - `docs/product_features.md`
  - `docs/design_review.md`
  - `docs/community_challenges.md`
  - `docs/privacy_sleep_sound.md`
  - `docs/strategy/2026-03_routine_planning_design_blueprint.md`
  - `docs/strategy/2026-03_lifebuddy_routine_master_strategy.md`
  - `docs/strategy/2026-03_lifebuddy_routine_detailed_spec.md`
  - `docs/strategy/2026-03_lifebuddy_routine_wireframe_text_spec.md`
  - `docs/strategy/2026-03_lifebuddy_home_copy_ko_en.md`

## 1) North Star

사용자 일상에 자연스럽게 스며드는 "라이프버디 기반 루틴 실행 코치"가 된다.
핵심은 기능 수보다 "오늘 바로 시작 가능한 다음 행동"을 명확히 제시하는 것이다.

## 2) 제품 원칙

1. Timer-first
- 모든 루틴(공부/운동/수면)은 타이머 실행으로 이어져야 한다.

2. Privacy-first
- 개인 민감 데이터는 최소 수집/목적 제한/삭제 경로를 명확히 한다.

3. Phase-first delivery
- 고난도 기능(실시간 지도 내비)은 단계 분리로 리스크를 통제한다.

## 3) 기능 단계 전략

## Phase 1 (즉시)

- 라이프버디: 일일 체크/퀘스트/성장 피드백 루프
- 공부 루틴: 템플릿 선택 + 단계형 타이머 + 완료 피드백
- 헬스 루틴: 부위/목표/장비 기준 추천 템플릿

완료 기준:
- 홈에서 "다음 액션" 1탭으로 세션 시작
- 추천 수락/거절 이벤트 추적

## Phase 2 (확장)

- 자전거: 정적 추천 경로 + 코스 미리보기 + 음성 큐
- 자전거 추천 고도화: 위치/시간대/난이도 기반 동적 후보 랭킹
- 헬스 루틴 고도화: 주간 피로도/빈도 기반 강도 자동 조정

완료 기준:
- 추천 정확도 관련 KPI 개선
- 배터리/권한/비용 예산 범위 내 운영

## Phase 3 (고난도)

- 자전거 실시간 경로 표시/이탈 감지/재경로

완료 기준:
- 백그라운드 위치 심사 리스크 대응 완료
- 지도 API 비용/쿼터 운영 체계 확보

## 4) 디자인 시스템 원칙

1. 브랜드 색상
- Coolors 자동 생성 팔레트에서 확정한 2색만 사용
- Primary: `#3D5A80`
- Secondary: `#E0FBFC`
- 나머지는 흰/검/회색 계열만 허용

2. 정보 계층
- 화면당 Primary CTA는 1개만 강하게 노출
- 나머지는 Secondary/Tertiary로 톤 다운

3. 시각 일관성
- 간격/라운드/타이포는 토큰으로 고정
- 신규 화면은 토큰 외 임의 스타일 정의 금지

4. 모션 규칙
- 과한 장식성보다 상태 전환 명확성 우선
- 로딩/완료/오류 피드백 애니메이션만 제한적으로 사용

## 5) KPI (최소 측정 세트)

- 루틴 시작률: 홈 진입 대비 시작 CTA 클릭 비율
- 루틴 완료율: 시작 세션 대비 완료 비율
- D1/D7 유지율
- 추천 수락률/거절률

## 6) 현재 백로그 우선순위

1. 라이프버디/루틴 코어 경험 정제(홈 다음 액션 + 일일 성장 루프)
2. 추천 엔진(규칙 기반) + 홈 카드 노출
3. 디자인 토큰 체계 확장(Timer/Sleep/More 화면)
4. 자전거 추천(비실시간) 모듈 설계

## 7) 비범위 (현재 분기)

- 실시간 턴바이턴 내비게이션
- 지도 이탈 자동 재탐색
- 과도한 그래픽/테마 분기(모드별 독립 색 체계)

## 8) Planning + Design Reference
- 실행용 기획/디자인 기준은 아래 문서를 우선한다.
  - `docs/strategy/2026-03_routine_planning_design_blueprint.md`
  - `docs/strategy/2026-03_lifebuddy_routine_master_strategy.md`
  - `docs/strategy/2026-03_lifebuddy_routine_detailed_spec.md`
  - `docs/strategy/2026-03_lifebuddy_routine_wireframe_text_spec.md`
  - `docs/strategy/2026-03_lifebuddy_home_copy_ko_en.md`
