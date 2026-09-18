# UI Productization Mobile QA Execution Context (2026-03-10)

Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10
Related:
- `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-execution_plan.md`
- `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-execution_checklist.md`
- `docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
- `docs/review/2026-03-10_ui-productization-refactor_status.md`
- `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
- `docs/design_review.md`

## 배경
- `UI productization refactor` 트랙은 코드 기준으로 거의 닫힌 상태다.
- 현재 남은 일은 새 구조 설계가 아니라 실제 모바일 폭에서의 QA 실행과 밀도 조정이다.
- 기존 상태 문서에서 남은 백로그는 모바일 시각 QA, `journal/cross-domain` 미세 조정, 예외 화면 발견 시 후속 review 문서 추가로 좁혀져 있다.

## 현재 기준 문서
- 모바일 QA 템플릿:
  `docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
- 상태 문서:
  `docs/review/2026-03-10_ui-productization-refactor_status.md`
- 상위 체크리스트:
  `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
- 디자인 리뷰:
  `docs/design_review.md`

## 고정 규칙
1. 디자인 가드레일
- 브랜드 강조 색상은 `#3D5A80`, `#98C1D9` 두 개만 사용한다.
- 배경과 보조 표면은 neutral 위주로 유지한다.
- hero를 제외한 과한 그라데이션, 과도한 glass, 다중 accent color 회귀를 허용하지 않는다.
- CTA 우선순위는 한 화면에서 명확해야 한다.

2. 수정 범위
- simulator/emulator에서 실제로 확인된 이슈만 수정한다.
- 구조 개편, unrelated cleanup, 취향 수준의 광범위 리디자인은 금지한다.
- empty/error/info, dialog/bottom sheet, snackbar의 공통 문법은 깨지지 않아야 한다.

3. 문서 규칙
- 상세 findings는 날짜형 review 문서로 분리한다.
- SSOT가 아닌 내용을 루트 문서에 중복 정의하지 않는다.
- 완료/대기 상태는 코드와 실제 QA 결과에 맞춰서만 갱신한다.

4. 실행 규칙
- 한 번에 체크리스트 한 항목만 수행한다.
- 각 항목 완료 시 즉시 체크리스트 상태를 갱신한다.
- 다음 항목은 완료 보고 후 사용자에게 알린다.

## QA 기준
- 기본 실행 flavor: `prod`
- iOS 실행 기준: simulator + `--flavor prod --dart-define=FLAVOR=prod`
- Android 실행 기준: emulator + `--flavor prod --dart-define=FLAVOR=prod`
- 확인 조합:
  - light / dark
  - Korean / English
  - Tier 1 -> Tier 3 순차 진행

## 로컬 실행 기준 확정 (2026-03-10)
- Flutter toolchain:
  - `flutter --version` 기준 `Flutter 3.40.0-0.2.pre`
- iOS runtime 가용 기기:
  - `iPhone 16`
  - `iPhone 16 Pro`
  - `iPhone 16e`
- iOS 매핑:
  - `iPhone 16` -> `iPhone 15 class`
  - `iPhone 16 Pro` -> `iPhone 15 Pro class`
  - `iPhone 16e` -> `SE-class/compact surrogate`
- Android AVD 가용 기기:
  - `Pixel_9a`
  - `Medium_Phone_API_36.0`
  - `Pixel_7_API_34`
- Android 매핑:
  - `Pixel_9a` -> `Pixel 8 class`
  - `Medium_Phone_API_36.0` -> `compact width Android surrogate`
- 기동 확인:
  - `xcrun simctl list devices available` 기준 `iPhone 16` boot 확인
  - `adb devices` 기준 `emulator-5554 device` 확인
  - `flutter devices` 기준 iOS simulator + Android emulator 인식 확인
- 비차단 참고:
  - `flutter devices`의 로컬 네트워크 physical iPhone/iPad browse 오류는 simulator/emulator QA와 무관한 노이즈로 본다.

## 성공 조건
- 모바일 QA가 문서상 템플릿이 아니라 실제 결과 기록 상태로 전환된다.
- 발견된 이슈가 코드/문서/재검수까지 닫힌다.
- 최종 보고 전 셀프체크와 전문가 리뷰 형식 보고를 수행한다.
