Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS Visual QA Rerun And Final Mobile Closure Context

## 현재 맥락

- 이전 follow-up으로 iOS simulator의 `health-Swift.h`, `FirebaseFirestoreInternal`, `FBLPromises` blocker는 해소됐다.
- 따라서 지금 남은 핵심은 blocker 때문에 미실행 상태였던 실제 iOS visual QA를 다시 수행하는 것이다.

## 고정 사실

- 로컬 iOS 기기 매트릭스는 `iPhone 16`, `iPhone 16 Pro`, `iPhone 16e`다.
- 기존 iOS Tier 1 harness는 `/Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart`를 사용한다.
- Android visual QA와 platform follow-up은 이미 닫힌 상태다.

## 작업 규칙

- iOS visual QA만 다룬다.
- 구조 개편, unrelated cleanup, 디자인 시스템 재정의는 하지 않는다.
- 한 번에 체크리스트 1개만 수행한다.
- 각 단계 후 체크리스트를 `완료`로 갱신한다.
- 실제 simulator에서 재현된 문제만 기록하고 수정 대상으로 삼는다.
