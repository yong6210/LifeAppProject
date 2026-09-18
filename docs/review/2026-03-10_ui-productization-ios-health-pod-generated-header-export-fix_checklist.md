Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS Health Pod Generated Header Export Fix Checklist

## 진행 체크리스트

- [완료] 1. `health-Swift.h` 누락 source 식별
- [완료] 2. `health` generated header export/import 경로 좁은 수정 적용
- [완료] 3. `pod install` 및 generated header 존재 상태 재검증
- [완료] 4. iOS simulator build gate rerun
- [완료] 5. 필요 시 iOS launch gate rerun 및 `FBLPromises` 재판정
- [완료] 6. findings/status/checklist 문서 동기화
- [완료] 7. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-health-pod-generated-header-export-fix_plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-health-pod-generated-header-export-fix_context.md`
  - `docs/review/2026-03-10_ui-productization-ios-health-pod-generated-header-export-fix_checklist.md`
- 직접 근거:
  - `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/HealthPlugin.m` 는 `#import <health/health-Swift.h>`를 사용함
  - `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/SwiftHealthPlugin.swift` 포함 여러 Swift 소스가 실제로 존재함
  - `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/health.podspec` 는 `s.public_header_files = 'Classes/**/*.h'`만 공개 header로 지정하고 있음
  - `Pods.xcodeproj`의 `health` target은 `PRODUCT_MODULE_NAME = health`, `MODULEMAP_FILE = Headers/Public/health/health.modulemap`, `SWIFT_INSTALL_OBJC_HEADER = YES`를 가짐
  - 현재 workspace와 build 산출물 검색 기준 `health-Swift.h` 파일은 실제로 발견되지 않음
- 원인 판정:
  - current first blocker는 `health` plugin이 generated Swift Objective-C header를 framework-style import `<health/health-Swift.h>`로 기대하지만, 현재 pod/public header 구성에서는 그 header가 public `Headers/Public/health` 경로로 노출되지 않는 구조로 좁혀짐
  - 즉 `Swift 소스 부재`가 아니라 `generated header visibility / import path mismatch`가 현재 source임
- 범위 판단:
  - 이번 단계는 source 식별과 문서 고정만 수행
  - plugin 소스 수정, pod install, build rerun은 아직 하지 않음

## 2번 완료 반영

- 적용 수정:
  - `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/HealthPlugin.m`
  - 기존 단일 import `#import <health/health-Swift.h>`를 Flutter plugin static pod 대응 패턴으로 교체
  - `__has_include(<health/health-Swift.h>)`가 가능하면 framework-style import를 유지하고, 아니면 `"health-Swift.h"` 로 fallback 하도록 변경
- 수정 의도:
  - current source가 `generated header visibility / import path mismatch`로 좁혀졌으므로, 가장 작은 수정은 generated compatibility header를 public module path와 local target path 양쪽에서 모두 찾도록 import 경로를 넓히는 것임
  - 이 패턴은 `flutter_tts`, `home_widget` 등 다른 Flutter plugin의 iOS Objective-C shim이 static-library style integration 대응에 사용하는 방식과 동일함
- 검증:
  - 수정 후 `HealthPlugin.m` 상단 import guard가 의도한 형태로 반영된 것을 직접 확인함
  - 이번 단계에서는 `pod install`, generated header materialization 확인, `flutter build`는 아직 실행하지 않음
- 범위 판단:
  - 이번 단계는 `health` plugin의 Objective-C shim 한 파일만 수정
  - `Podfile`, `Pods.xcodeproj`, app source, Android 코드는 건드리지 않음

## 3번 완료 반영

- 실행 근거:
  - `cd /Users/yumin/development/Flutter_Project/life_app/ios && pod install`
  - `readlink /Users/yumin/development/Flutter_Project/life_app/ios/.symlinks/plugins/health`
  - `sed -n '1,20p' /Users/yumin/development/Flutter_Project/life_app/ios/.symlinks/plugins/health/ios/Classes/HealthPlugin.m`
  - `find /Users/yumin/development/Flutter_Project/life_app /Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4 -name 'health-Swift.h'`
- 재검증 결과:
  - `pod install`은 `Pod installation complete!`로 정상 종료됨
  - `ios/.symlinks/plugins/health`는 계속 `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/`를 가리킴
  - symlink plugin 경로의 `HealthPlugin.m`에도 `__has_include(<health/health-Swift.h>) ... #import "health-Swift.h"` import guard가 그대로 유지됨
  - pre-build 시점의 workspace / pub-cache 검색 기준 `health-Swift.h` 파일은 여전히 발견되지 않음
- 판정:
  - 수정한 import fallback은 pod install 이후에도 덮어써지지 않고 유지됨
  - generated compatibility header는 여전히 pre-build 파일로 materialize 되지 않으므로, 다음 단계의 build rerun으로 fallback import가 실제 compile blocker를 해소하는지 확인해야 함

## 4번 완료 반영

- 실행 근거:
  - `flutter build ios --debug --simulator --flavor prod -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`
- rerun 결과:
  - build는 이번에는 `health/health-Swift.h file not found` compile blocker에서 멈추지 않음
  - 즉 `HealthPlugin.m`의 import fallback 수정으로 기존 current first blocker는 재현되지 않음
  - 새 first blocker는 linker 단계의 `Framework 'FirebaseFirestoreInternal' not found`임
  - Xcode summary는 `Linker command failed with exit code 1`로 종료됨
- 판정:
  - `health` generated header export/import 경로 보정은 실제로 compile blocker를 한 단계 넘기는 데 성공함
  - current first blocker는 이제 `FirebaseFirestoreInternal` linkage 문제로 이동함
  - launch gate는 아직 성립하지 않으므로, 다음 단계는 build 이후 launch rerun이 아니라 이 새 linker blocker를 문서에 반영하고 필요 시 후속 범위를 분리하는 것임

## 5번 완료 반영

- 실행 판단:
  - 이번 단계에서는 `flutter run`, `xcrun simctl launch booted com.ymcompany.lifeapp`를 실행하지 않음
  - 이유는 현재 build가 app bundle 생성 전 linker 단계에서 `Framework 'FirebaseFirestoreInternal' not found`로 먼저 실패하기 때문임
  - 따라서 launch 가능한 산출물이 없어 iOS launch gate rerun 조건이 성립하지 않음
- `FBLPromises` 재판정:
  - 이번 턴에서는 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`를 새로 재검증하지 못함
  - `FBLPromises.framework`는 여전히 `last known fallback blocker`로만 유지됨
  - 새 current first blocker는 `FirebaseFirestoreInternal` linkage 문제이고, 이를 먼저 해결해야 launch gate와 `FBLPromises`를 다시 판정할 수 있음
- 범위 판단:
  - 이번 단계는 `launch rerun 필요 여부 및 가능성 판정`만 수행
  - 코드 수정, pod 설정 수정, 추가 build rerun은 하지 않음

## 6번 완료 반영

- 동기화 대상:
  - `/Users/yumin/development/Flutter_Project/life_app/docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `/Users/yumin/development/Flutter_Project/life_app/docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
  - `/Users/yumin/development/Flutter_Project/life_app/docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `/Users/yumin/development/Flutter_Project/life_app/docs/review/2026-03-10_ui-productization-ios-health-pod-generated-header-export-fix_checklist.md`
- 반영 내용:
  - current first blocker를 `health/health-Swift.h` compile blocker에서 linker 단계의 `Framework 'FirebaseFirestoreInternal' not found`로 갱신
  - `health-Swift.h` import fallback 수정으로 기존 compile blocker가 해소됐다는 점을 명시
  - build가 app bundle 생성 전 linker 단계에서 멈추므로 launch rerun은 아직 불가하고, `FBLPromises.framework`는 `last known fallback blocker`로만 유지된다는 점을 고정
  - 새 dedicated follow-up 문서 `2026-03-10_ui-productization-ios-health-pod-generated-header-export-fix_checklist.md` 연결 추가
- 범위 판단:
  - 이번 단계는 SSOT 문서 동기화만 수행
  - 코드 수정, pod 설정 수정, 추가 build/launch 실행은 하지 않음

## 7번 완료 반영

- 셀프체크 결과:
  - 누락 요구사항 없음
  - `health-Swift.h` compile blocker 해소, `FirebaseFirestoreInternal` linker blocker 노출, launch rerun 불가 판정, SSOT 문서 동기화까지 체크리스트 흐름이 모두 맞게 반영됨
  - `FBLPromises.framework`는 이번 턴에서 재검증하지 않았고 `last known fallback blocker`로 일관되게 유지됨
  - 보안 영향 없음
  - persisted 변경 범위는 `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/HealthPlugin.m`와 review 문서들로 제한됨
- 전문가 판단:
  - 이번 범위의 수정은 `health` plugin import shim 한 파일만 건드린 좁은 수정으로 과하지 않음
  - 현재 더 진행하려면 launch를 억지로 재시도하는 것이 아니라, 새 current first blocker인 `FirebaseFirestoreInternal` linkage 문제를 별도 범위로 다루는 것이 맞음
- 범위 판단:
  - 이번 단계는 셀프체크 및 최종 전문가 판단만 수행
  - 코드 수정, pod 설정 수정, 추가 build/launch 실행은 하지 않음
