Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS Build-Space Recovery And Blocker Revalidation Context

## 왜 이 작업을 하나

- `grpc copy-free materialization` follow-up으로 internal `pod install`의 `post_integrate` copy failure는 해소됐다.
- 하지만 가장 최근 `flutter build ios --debug --simulator`는 Xcode build 단계에서 `No space left on device`로 중단됐다.
- 따라서 지금은 새 코드 수정이 아니라 build 환경 공간을 회복해 실제 code blocker를 다시 드러내는 것이 우선이다.

## 고정 사실

- 현재 시스템 여유 공간은 `/` 기준 `30Gi`, `/System/Volumes/Data` 기준 `30Gi`다.
- 현재 주요 재생성 가능 산출물 점유량은 다음과 같다.
  - `/Users/yumin/development/Flutter_Project/life_app/build/ios`: `14G`
  - `/Users/yumin/Library/Developer/Xcode/DerivedData`: `2.1G`
  - `/var/folders/5h/1f0yff150ld49pp7ntdbl6l40000gn/T/flutter_tools.aQgjCK`: `143M`
- `build/ios` 내부에서는 다음 simulator build 산출물이 대부분을 차지한다.
  - `Debug-prod-iphonesimulator`: `5.7G`
  - `Debug-dev-iphonesimulator`: `3.9G`
  - `Debug-staging-iphonesimulator`: `3.9G`
- `DerivedData` 내부에서는 `ModuleCache.noindex`가 `2.1G`로 가장 크다.

## 작업 규칙

- 재생성 가능한 iOS/Xcode 빌드 산출물만 다룬다.
- 한 번에 체크리스트 1개만 수행한다.
- 각 단계 후 체크리스트를 `완료`로 갱신한다.
- 각 단계 후 누락 요구사항, 예외 처리 위험, 보안 영향, 문서 일관성을 셀프체크한다.
- `Pods`, source files, user documents, simulator app data는 지우지 않는다.

## 참고 문서

- `docs/review/2026-03-10_ui-productization-refactor_status.md`
- `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
- `docs/review/2026-03-10_ui-productization-ios-grpc-copy-free-materialization-fix_checklist.md`
