# UI Productization iOS CocoaPods Integration Persistence Fix Plan

- Status: Active
- Owner: Engineering / Design
- Last Updated: 2026-03-10

## 목표

- `pod install` 이후에도 iOS CocoaPods integration이 유지되도록 고쳐 `FBLPromises.framework` launch blocker의 실제 원인을 제거한다.

## 실행 계획

1. `pod install` 시 `[CP] Embed Pods Frameworks`가 왜 삭제되는지 CocoaPods integration source를 식별한다.
2. `Podfile` 또는 `post_install`에서 persistence되는 수정 경로를 고른다.
3. `pod install`을 다시 실행해 수정이 유지되는지 확인한다.
4. `flutter run`과 `xcrun simctl launch`로 simulator launch gate를 재검증한다.
5. findings/status/checklist 문서를 최신 상태로 동기화한다.

## 완료 기준

- `pod install` 이후에도 필요한 build phase 또는 integration 구성이 유지된다.
- `Runner.app/Frameworks`와 launch 결과가 실제로 개선된다.
- 관련 review 문서들이 같은 결론을 반영한다.
