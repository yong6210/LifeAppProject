Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS gRPC Copy-Free Materialization Fix Plan

## 목표

- `ios/Podfile`의 `materialize_grpc_legacy_private_headers(installer)` helper에서 `FileUtils.cp(...)`를 제거하거나 대체해, `flutter build` 경로의 internal `pod install`이 `post_integrate`에서 멈추지 않게 만든다.
- `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` legacy path를 copy 없이 안정적으로 만족시켜 iOS simulator build를 다음 blocker까지 진행시킨다.

## 현재 상태

- current first blocker는 `flutter build ios --debug --simulator` 경로의 internal `pod install` `post_integrate` hook failure다.
- 직접 실패 지점은 `ios/Podfile` helper 내부 `FileUtils.cp(...)`다.
- baseline fallback blocker는 여전히 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`다.

## 실행 설계

1. 현재 helper가 만들어내는 `grpc` legacy path와 `gRPC-Core.modulemap` symlink 상태를 기준으로, copy-free materialization의 최소 수정 방향을 확정한다.
2. `ios/Podfile` helper에서 `FileUtils.cp(...)`를 제거하고, legacy path를 symlink-only 방식으로 만족시키는 좁은 수정만 적용한다.
3. `pod install` 후 `ios/Pods/Headers/Private/grpc`와 `ios/Pods/Headers/Private/gRPC-Core/grpc/gRPC-Core.modulemap` 상태를 다시 확인한다.
4. `flutter build ios --debug --simulator --flavor prod -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`로 build gate를 다시 확인한다.
5. 결과를 review/status/checklist 문서에 동기화한다.

## 완료 기준

- internal `pod install`의 `post_integrate`에서 `FileUtils.cp(...)` 관련 실패가 사라진다.
- `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` legacy path가 copy-free 방식으로 안정적으로 materialize 된다.
- iOS simulator build가 현재 `grpc` hook failure를 넘겨 다음 blocker까지 진행한다.

## 제외 범위

- Android 변경
- UI 수정
- broad CocoaPods integration 재설계
- 반복적인 `project.pbxproj` 수동 patch
