# UI Productization iOS CocoaPods Integration Persistence Fix Context

- Status: Active
- Owner: Engineering / Design
- Last Updated: 2026-03-10

## 배경

- iOS simulator blocker의 직접 증상은 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`다.
- 수동 `project.pbxproj` patch로 `[CP] Embed Pods Frameworks` phase를 넣어도, 다음 `flutter run` 중 다시 수행되는 `pod install` 이후 phase가 사라진다.
- 따라서 이번 범위는 `pbxproj` 직접 수정이 아니라 `pod install`이 생성하는 integration source 자체를 고치는 작업이다.

## 작업 규칙

- iOS CocoaPods integration 문제만 다룬다.
- 한 번에 체크리스트 1개만 수행한다.
- 각 단계 후 체크리스트를 `완료`로 갱신한다.
- 각 단계 후 누락 요구사항, 예외 처리 위험, 보안 영향, 문서 일관성을 셀프체크한다.
- UI 수정, Android 변경, unrelated cleanup, 단순 `pbxproj` 재패치는 범위에서 제외한다.
