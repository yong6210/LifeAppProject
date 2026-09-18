# UI Productization iOS gRPC Post-Install Copy Failure Fix Plan

- Status: Draft
- Owner: Engineering / Design
- Last Updated: 2026-03-10

## 목적

`flutter build` 경로의 internal `pod install`에서 재현되는
`post_install` copy failure를 제거해 iOS simulator build gate를 다시 여는 것이 목표입니다.

## 실행 계획

1. `post_install` copy failure의 최소 재현 조건과 제거 방향을 확정한다.
2. `post_install`에서 실제 copy를 제거하거나 no-op guard만 남기고,
   legacy path materialization은 더 늦은 안전 시점으로 제한한다.
3. `pod install -> legacy path 확인 -> flutter build ios --debug --simulator -> 필요 시 flutter run`
   순서로 재검증한다.

## 완료 기준

- `flutter build` 경로의 internal `pod install`이 더 이상 `FileUtils.cp(...)`에서 실패하지 않는다.
- iOS simulator build가 다음 blocker까지 진행한다.
- 이후 잔여 blocker를 다시 명확히 판정할 수 있다.
