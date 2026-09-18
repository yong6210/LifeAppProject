# UI Productization iOS Simulator Launch Blocker Resolution Context

- Status: Active
- Owner: Engineering / Design
- Last Updated: 2026-03-10

## 배경

- UI productization mobile QA 트랙과 Android platform follow-up은 종료됐다.
- 현재 남은 open issue는 iOS simulator의 `FBLPromises.framework` launch blocker 1건이다.

## 현재까지 확인된 사실

- `Runner.debug.dylib`는 `@rpath/FBLPromises.framework/FBLPromises`를 요구한다.
- 실제 설치된 `Runner.app/Frameworks`에는 `App.framework`, `Flutter.framework`만 있었고 `FBLPromises.framework`가 없었다.
- `Runner` target의 `[CP] Embed Pods Frameworks` phase는 수동 복구했지만 실제 framework copy는 아직 일어나지 않았다.

## 작업 규칙

- iOS platform/runtime 문제만 다룬다.
- 한 번에 체크리스트 1개만 수행한다.
- 각 단계 후 체크리스트를 `완료`로 갱신한다.
- 매 단계 후 누락 요구사항, 예외 처리 위험, 보안 영향, 문서 일관성을 셀프체크한다.
- UI 수정, Android 변경, unrelated cleanup, 디자인 문서 수정은 범위에서 제외한다.
