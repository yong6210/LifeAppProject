Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS gRPC Modulemap Build Blocker Fix Checklist

## 진행 체크리스트

- [완료] 1. `gRPC-Core.modulemap` 누락 source 식별
- [완료] 2. `grpc` header/modulemap generation 또는 include 경로 좁은 수정 적용
- [완료] 3. `pod install` 및 iOS simulator build 재검증
- [완료] 4. iOS simulator launch gate 재검증
- [완료] 5. findings/status/checklist 문서 동기화
- [완료] 6. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-build-blocker_plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-build-blocker_context.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-build-blocker_checklist.md`
- 실제 누락 경로 확인:
  - Xcode build와 `flutter run`은 `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` 누락으로 실패함
  - 실제 파일 시스템에는 해당 경로가 존재하지 않음
- 실제 생성 경로 확인:
  - CocoaPods가 만든 gRPC header tree는 `ios/Pods/Headers/Private/gRPC-Core`와 `ios/Pods/Headers/Public/gRPC-Core` 아래에 존재함
  - 실제 modulemap 파일은 `ios/Pods/Target Support Files/gRPC-Core/gRPC-Core.modulemap`에만 존재하고, `Pods/Headers` 아래에는 `gRPC-Core.modulemap`이 생성되지 않음
- generated config mismatch 확인:
  - `Pods-Runner.debug-prod.xcconfig`의 `OTHER_CFLAGS`와 `OTHER_SWIFT_FLAGS`는 `${PODS_ROOT}/Headers/Private/grpc/gRPC-Core.modulemap`를 직접 참조함
  - `FirebaseFirestore.debug.xcconfig`, `firebase_core.debug.xcconfig`, `firebase_auth.debug.xcconfig`, `firebase_crashlytics.debug.xcconfig`, `cloud_firestore.debug.xcconfig`도 같은 경로를 참조함
  - 반면 같은 generated configs의 `HEADER_SEARCH_PATHS`는 `Headers/Public/gRPC-Core`와 `Headers/Private/gRPC-Core`를 사용함
- gRPC target 설정 확인:
  - `Target Support Files/gRPC-Core/gRPC-Core.debug.xcconfig`는 `HEADER_SEARCH_PATHS`에 `Headers/Private/gRPC-Core`, `Headers/Public/gRPC-Core`를 넣음
  - `gRPC-Core.modulemap` 자체는 module name `grpc`를 선언하지만, CocoaPods header tree 디렉터리명은 `grpc`가 아니라 `gRPC-Core`로 잡혀 있음
- 결론:
  - 현재 build blocker의 직접 source는 `modulemap reference path mismatch`임
  - 구체적으로는 Firebase/Runner 쪽 generated xcconfig가 없는 `Headers/Private/grpc/gRPC-Core.modulemap`를 참조하는 반면, CocoaPods는 실제 header tree를 `Headers/Private/gRPC-Core`로 만들고 modulemap은 `Target Support Files/gRPC-Core`에만 둠
  - 다음 단계는 이 mismatch를 메우는 가장 좁은 persistent fix를 적용하는 것임

## 2번 완료 반영

- 적용 수정:
  - `ios/Podfile`
  - `post_install`에 `grpc` legacy path shim 추가
  - `Target Support Files/gRPC-Core/gRPC-Core.modulemap`를 source로 사용
  - `Headers/Private/grpc -> Headers/Private/gRPC-Core/grpc` symlink를 매 `pod install` 후 재생성
  - legacy path 아래 `gRPC-Core.modulemap`를 복사해 Firebase/Runner generated xcconfig 기대 경로를 충족
- 수정 의도:
  - CocoaPods generated xcconfig를 직접 patch하지 않고, `pod install` 때마다 생성물이 끝난 뒤 legacy expected path를 자동으로 복원하는 persistent fix를 적용
  - 실제 header tree 구조는 유지한 채, 없는 `Headers/Private/grpc/gRPC-Core.modulemap` 경로만 보정
- 검증:
  - `ruby -c ios/Podfile` -> `Syntax OK`
  - `git diff -- ios/Podfile` 기준 이번 단계의 새 수정은 `require 'fileutils'`와 `post_install grpc shim` 추가로 제한됨
- 범위 판단:
  - 이번 단계는 `Podfile`의 post-install integration shim만 수정
  - 실제 `pod install` 결과와 iOS simulator build 복구 여부는 3번에서 검증해야 함

## 3번 완료 반영

- 실행 근거:
  - `pod install`
  - `ls -la ios/Pods/Headers/Private/grpc`
  - `flutter build ios --debug --simulator --flavor prod -t tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`
- `pod install` 결과:
  - install 자체는 정상 완료됨
  - 하지만 `ios/Pods/Headers/Private/grpc` legacy 경로는 생성되지 않았고 `gRPC-Core.modulemap`도 여전히 없음
  - 따라서 이번 `post_install grpc shim`은 현재 형태로는 실제 파일 배치까지 반영되지 못했음
- build 결과:
  - fresh `flutter build ios --debug --simulator`는 다시 같은 오류로 실패함
  - 직접 오류는 `module map file '/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap' not found`
  - 추가 Xcode 메시지는 `Command SwiftEmitModule failed with a nonzero exit code`
- 결론:
  - 2번 수정은 persisted code에는 반영됐지만, `pod install` 후 실제 legacy path 생성에는 실패함
  - iOS simulator build blocker는 그대로 유지되며, 다음 수정은 `post_install` 실행 시점/경로 계산 자체를 다시 좁히는 쪽이어야 함

## 4번 완료 반영

- 실행 근거:
  - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
- 확인 결과:
  - fresh launch gate 재검증도 Xcode build 단계에서 즉시 차단됨
  - 직접 오류는 다시 `module map file '/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap' not found`
  - 추가 Xcode 메시지는 `Command SwiftEmitModule failed with a nonzero exit code`
  - `Could not build the application for the simulator`로 종료돼 install 또는 actual launch 단계까지 도달하지 못함
- 판정:
  - 현재 checkpoint에서 iOS simulator launch gate의 선행 blocker는 여전히 `gRPC-Core.modulemap` build failure임
  - 따라서 `FBLPromises` runtime 상태는 이 경로에서 아직 다시 판정할 수 없음

## 5번 완료 반영

- 동기화 대상:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-build-blocker_checklist.md`
- 반영 내용:
  - iOS open issue 표현을 `FBLPromises` 단일 blocker에서 `현재 first blocker는 gRPC-Core.modulemap build failure, baseline fallback blocker는 FBLPromises dyld crash` 구조로 재고정
  - `ios/Podfile`의 `post_install grpc shim` 시도는 persisted 변경으로 남아 있지만, `pod install` 후 실제 `ios/Pods/Headers/Private/grpc` 경로를 만들지 못했다는 점을 명시
  - refactor SSOT 문서들에 새 follow-up 문서 `2026-03-10_ui-productization-ios-grpc-modulemap-build-blocker_checklist.md` 연결을 추가
- 범위 판단:
  - 이번 단계는 문서 동기화만 수행
  - 코드/빌드 설정 추가 변경은 없음

## 6번 완료 반영

- 셀프체크 기준:
  - 누락 요구사항:
    - 체크리스트 1~5의 실행 근거, 실패 결과, SSOT 동기화까지 모두 문서에 반영됨
    - 현재 open issue는 `gRPC-Core.modulemap` build blocker와 baseline fallback `FBLPromises` dyld crash로 일관되게 정리됨
  - 예외 처리/로직 위험:
    - persisted 코드 변경은 `ios/Podfile`의 `use_frameworks! :linkage => :static` 제거와 `post_install grpc shim` 추가, 그리고 그에 따른 `ios/Podfile.lock` checksum 변경으로 제한됨
    - 현재 shim은 기대 경로를 만들지 못해 효과가 없지만, install을 추가로 깨뜨리지는 않음
  - 보안 영향:
    - 네트워크, 권한, 인증, 런타임 비밀값 처리에는 영향 없음
  - 문서 일관성:
    - `refactor status`, `mobile QA findings`, `refactor checklist`, 현재 checklist가 같은 blocker 서술을 사용함
- 전문가 판단:
  - 현재 수정은 문제를 `generated config mismatch`까지 좁히는 데는 성공했지만, `post_install` shim은 실행 시점 또는 target path 가정이 맞지 않아 실제 복구책으로는 불충분함
  - 따라서 이 트랙은 `원인 축소 + 실패한 시도 기록 + 다음 범위 정의`까지는 완료됐고, blocker 자체는 해결되지 않은 상태로 닫는 것이 맞음
  - 다음 유효 범위는 `post_install` 동작 시점/헤더 생성 시점 검증 또는 generated xcconfig/modulemap 입력 자체를 바꾸는 새 follow-up임
