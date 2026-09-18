# UI Productization iOS gRPC Modulemap Persistence Fix Context

- Status: Active
- Owner: Engineering / Design
- Last Updated: 2026-03-10

## 현재 맥락

- persisted 변경은 `ios/Podfile`, `ios/Podfile.lock` 두 파일이다.
- 현재 `ios/Podfile`은 다음을 포함한다.
  - `use_frameworks! :linkage => :static` 제거
  - `post_install grpc shim` 추가
- 최신 실행 결과에서 iOS simulator의 first blocker는 여전히 다음 오류다.
  - `module map file '/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap' not found`

## 이미 확인된 사실

- generated xcconfig와 `Pods.xcodeproj`의 `gRPC-Core` target build settings는 legacy path `Headers/Private/grpc/gRPC-Core.modulemap`를 기대한다.
- 실제 CocoaPods 산출물은 `Headers/Private/gRPC-Core`와 `Target Support Files/gRPC-Core/gRPC-Core.modulemap` 쪽에 생성된다.
- 현재 `post_install grpc shim`은 문법상 유효하지만, `pod install` 후 실제 legacy path를 만들지 못했다.

## 이번 범위의 작업 규칙

- iOS `grpc` build blocker만 다룬다.
- 한 번에 체크리스트 1개만 수행한다.
- 각 단계 후 체크리스트를 `완료`로 갱신한다.
- 각 단계 후 누락 요구사항, 예외 처리 위험, 보안 영향, 문서 일관성을 셀프체크한다.
- 수동 `pbxproj` patch, broad CocoaPods 전략 변경, Android/UI 변경은 제외한다.
