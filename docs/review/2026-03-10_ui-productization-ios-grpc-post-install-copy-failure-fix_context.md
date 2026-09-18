# UI Productization iOS gRPC Post-Install Copy Failure Fix Context

- Status: Active
- Owner: Engineering / Design
- Last Updated: 2026-03-10

## 현재 맥락

- persisted 변경은 `ios/Podfile`, `ios/Podfile.lock` 두 파일이다.
- 현재 `ios/Podfile`에는 다음이 포함돼 있다.
  - `use_frameworks! :linkage => :static` 제거
  - `materialize_grpc_legacy_private_headers(installer)` helper
  - `post_install` 호출
  - `post_integrate` 호출

## 이미 확인된 사실

- manual `pod install`에서는 `ios/Pods/Headers/Private/grpc` symlink와
  `gRPC-Core.modulemap` materialization이 성공한다.
- `flutter build ios --debug --simulator`는 내부 `pod install`의 `post_install` 단계에서
  `FileUtils.cp(...)` 실패로 중단된다.
- stacktrace 기준 실패 지점은 `ios/Podfile`의 helper 내부 copy 라인이다.
- baseline fallback 이슈는 여전히 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`다.

## 이번 범위의 작업 규칙

- `grpc hook ordering / copy timing`만 다룬다.
- 한 번에 체크리스트 1개만 수행한다.
- 각 단계 후 체크리스트를 `완료`로 갱신한다.
- 각 단계 후 누락 요구사항, 예외 처리 위험, 보안 영향, 문서 일관성을 셀프체크한다.
- broad CocoaPods 전략 변경, unrelated iOS cleanup, Android/UI 수정은 제외한다.
