# UI Productization iOS gRPC Modulemap Persistence Fix Plan

- Status: Draft
- Owner: Engineering / Design
- Last Updated: 2026-03-10

## 목적

`ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` 누락을
지속 가능하게 해소해 iOS simulator build를 다시 통과시키는 것이 목표입니다.

## 실행 계획

1. `post_install grpc shim`이 실제 legacy path를 만들지 못한 직접 원인을 식별한다.
2. 수정 전략을 두 갈래로 비교한다.
   - `post_install`/`post_integrate` 시점 보정으로 legacy path를 실제 생성
   - generated xcconfig / build setting이 legacy path를 참조하지 않도록 입력 자체를 수정
3. 가장 좁고 재현 가능한 경로만 적용한다.
4. `pod install -> legacy path 확인 -> flutter build ios --debug --simulator -> flutter run` 순서로 재검증한다.

## 완료 기준

- `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` 또는 동등한 기대 경로가 실제로 materialize 된다.
- iOS simulator build가 `gRPC-Core.modulemap not found` 없이 진행된다.
- 이후 launch gate에서 `FBLPromises` fallback 상태를 다시 판정할 수 있다.
