# UI Productization Mobile QA Execution Plan (2026-03-10)

Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10
Related:
- `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-execution_context.md`
- `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-execution_checklist.md`
- `docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
- `docs/review/2026-03-10_ui-productization-refactor_status.md`
- `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
- `docs/design_review.md`
- `docs/release_readiness.md`

## 목표
- iPhone/Android simulator 기준으로 현재 productized UI의 실제 모바일 시각 품질을 검수한다.
- 발견 이슈를 날짜형 review 문서로 분리해 재현 조건과 수정 범위를 고정한다.
- 구조 개편 없이 확인된 이슈만 좁게 수정하고, 기존 상태/체크리스트 문서를 최신화한다.

## 실행 순서
1. 모바일 QA 실행 기준 확정
- flavor, 디바이스 매트릭스, locale/theme 범위, 우선 검수 화면, 기록 형식을 고정한다.
- simulator/emulator가 실제로 기동되는지 확인해 QA 시작 게이트를 연다.

2. iOS simulator QA
- `iPhone 16`, `iPhone 16 Pro`, compact-width 대체 기종을 사용한다.
- `light/dark`, `ko/en` 조합으로 Tier 1 화면부터 확인한다.
- 결과를 `Pass / Issue / Follow-up` 형식으로 `mobile-visual-qa` 문서에 누적한다.

3. Android emulator QA
- `Pixel_9a`와 compact-width 대체 AVD를 우선 사용한다.
- iOS와 같은 체크 포맷으로 Tier 1 -> Tier 3 순서로 확인한다.

4. findings 분리
- `Issue`가 발생한 항목만 날짜형 findings 문서로 분리한다.
- 각 항목에 재현 조건, 원인 후보, 수정 대상 파일, 우선순위를 기록한다.

5. 좁은 수정
- overflow, spacing, typography, hierarchy, tap target, dialog/sheet overflow 같은 실제 확인 이슈만 수정한다.
- 구조 리팩터링, unrelated cleanup, 새 시각 규칙 추가는 하지 않는다.

6. 재검수 및 문서 동기화
- 수정 화면만 iOS/Android에서 재확인한다.
- `status`, `checklist`, `design_review`를 필요한 범위에서만 갱신한다.

## 완료 기준
- `docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`에 실제 QA 결과가 기록됨
- 발견 이슈가 있으면 날짜형 findings 문서가 생성됨
- 수정이 필요한 경우 실제 재현 이슈만 해결되고 재검수 결과가 남음
- `docs/review/2026-03-10_ui-productization-refactor_status.md`와
  `docs/review/2026-03-10_ui-productization-refactor_checklist.md`가 최신 상태와 일치함

## 범위 제한
- 기본 flavor는 `prod`이며, 실행 차단 시에만 `staging`으로 낮추고 이유를 기록한다.
- 이번 트랙은 모바일 QA와 미세 조정이 목적이며, 대형 구조 변경은 범위 밖이다.
- `journal`, `cross-domain`은 실제 확인 이슈가 없으면 수정하지 않는다.
