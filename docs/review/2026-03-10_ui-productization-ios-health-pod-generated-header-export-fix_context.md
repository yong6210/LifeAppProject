Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS Health Pod Generated Header Export Fix Context

## 왜 이 작업을 하나

- build-space recovery 이후 `No space left on device`는 더 이상 current blocker가 아니다.
- 가장 최근 iOS simulator build rerun의 current first blocker는 `Lexical or Preprocessor Issue: 'health/health-Swift.h' file not found`다.
- launch gate는 app bundle 생성 전에 막히므로, 먼저 `health` pod의 generated header export 문제를 해소해야 한다.

## 고정 사실

- `health-13.1.4` plugin의 [HealthPlugin.m](/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/HealthPlugin.m) 는 `#import <health/health-Swift.h>`를 직접 사용한다.
- 같은 plugin에는 Swift 소스 [SwiftHealthPlugin.swift](/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/SwiftHealthPlugin.swift) 가 실제 존재한다.
- [health.podspec](/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/health.podspec) 는 `s.public_header_files = 'Classes/**/*.h'`, `DEFINES_MODULE = YES`, `s.swift_version = '5.0'`를 사용한다.
- `Pods.xcodeproj`의 `health` target은 `PRODUCT_MODULE_NAME = health`, `MODULEMAP_FILE = Headers/Public/health/health.modulemap`, `SWIFT_INSTALL_OBJC_HEADER = YES`를 가진다.
- 현재 workspace와 build 산출물 검색 기준 `health-Swift.h` 파일은 실제로 발견되지 않았다.

## 작업 규칙

- 이번 범위는 `health` pod compile blocker만 다룬다.
- 한 번에 체크리스트 1개만 수행한다.
- 각 단계 후 체크리스트를 `완료`로 갱신한다.
- 각 단계 후 누락 요구사항, 예외 처리 위험, 보안 영향, 문서 일관성을 셀프체크한다.
- `grpc`, `FBLPromises`, Android, UI는 이번 단계에서 직접 수정하지 않는다.

## 참고 문서

- `docs/review/2026-03-10_ui-productization-refactor_status.md`
- `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
- `docs/review/2026-03-10_ui-productization-ios-build-space-recovery-and-blocker-revalidation_checklist.md`
