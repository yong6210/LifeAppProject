Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS Visual QA Rerun And Final Mobile Closure Plan

## 목표

- iOS simulator launch blocker 해소 이후 실제 iOS visual QA를 다시 실행해 Tier 1, Tier 2~3 판정을 완료한다.

## 실행 계획

1. 새 iOS visual QA rerun 범위를 문서로 고정한다.
2. `iPhone 16` simulator에서 Tier 1 harness를 실행하고, light/en 및 dark/ko 조합 기준 결과를 다시 판정한다.
3. 필요하면 `iPhone 16 Pro`, `iPhone 16e`로 재현 확인을 좁게 추가한다.
4. Tier 2~3도 같은 방식으로 rerun한다.
5. 실제 이슈가 있으면 findings 문서를 갱신하고, 그 이슈만 좁게 수정한 뒤 재검수한다.
6. 최종적으로 mobile QA, findings, status, checklist 문서를 모두 현재 결과와 맞춘다.

## 완료 기준

- iOS Tier 1, Tier 2~3 결과가 실제 simulator rerun 기준으로 문서에 채워진다.
- 필요한 수정이 있으면 재검수까지 끝난다.
- SSOT 문서가 최신 QA 상태와 일치한다.
