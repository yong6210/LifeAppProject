Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS gRPC Copy-Free Materialization Fix Context

## 왜 이 작업을 하나

- iOS simulator follow-up의 current first blocker는 `missing modulemap` 그 자체가 아니라 `ios/Podfile` helper 내부 `FileUtils.cp(...)` 실패다.
- 현재 helper는 `grpc` legacy path를 만들기 위해 symlink와 copy를 함께 사용하고 있는데, internal `pod install`의 `post_integrate` 경로에서 copy가 안전하게 유지되지 않는다.
- 이 blocker를 넘겨야 다음 iOS blocker인 `FBLPromises` runtime linkage 상태를 다시 판정할 수 있다.

## 고정 사실

- `ios/Pods/Headers/Private/grpc`는 현재 `ios/Pods/Headers/Private/gRPC-Core/grpc`를 가리키는 symlink다.
- `ios/Pods/Headers/Private/gRPC-Core/grpc/gRPC-Core.modulemap`는 현재 broken symlink 상태다.
- 현재 symlink target은 `../../../Target Support Files/gRPC-Core/gRPC-Core.modulemap`인데, 실제 올바른 relative path는 `../../../../Target Support Files/gRPC-Core/gRPC-Core.modulemap`다.
- source modulemap은 `ios/Pods/Target Support Files/gRPC-Core/gRPC-Core.modulemap`에 실제 존재한다.

## 작업 규칙

- 이번 범위는 `ios/Podfile`의 `grpc` helper만 다룬다.
- 한 번에 체크리스트 1개만 수행한다.
- 각 단계 후 체크리스트를 `완료`로 갱신한다.
- 각 단계 후 누락 요구사항, 예외 처리 위험, 보안 영향, 문서 일관성을 셀프체크한다.
- broad CocoaPods 전략 변경, Android 수정, UI 수정은 하지 않는다.

## 참고 문서

- `docs/review/2026-03-10_ui-productization-refactor_status.md`
- `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
- `docs/review/2026-03-10_ui-productization-ios-grpc-post-install-copy-failure-fix_checklist.md`
- `ios/Podfile`
