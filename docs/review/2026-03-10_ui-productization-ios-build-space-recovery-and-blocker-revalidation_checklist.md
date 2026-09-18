Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS Build-Space Recovery And Blocker Revalidation Checklist

## 진행 체크리스트

- [완료] 1. iOS build-space recovery 범위와 삭제 대상 고정
- [완료] 2. 재생성 가능한 iOS/Xcode 빌드 산출물 정리
- [완료] 3. 디스크 공간 회복 상태 재검증
- [완료] 4. iOS simulator build gate rerun
- [완료] 5. 필요 시 iOS launch gate rerun 및 `FBLPromises` 재판정
- [완료] 6. findings/status/checklist 문서 동기화
- [완료] 7. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-build-space-recovery-and-blocker-revalidation_plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-build-space-recovery-and-blocker-revalidation_context.md`
  - `docs/review/2026-03-10_ui-productization-ios-build-space-recovery-and-blocker-revalidation_checklist.md`
- 현재 공간 상태:
  - `/` 여유 공간: `30Gi`
  - `/System/Volumes/Data` 여유 공간: `30Gi`
  - `/Users/yumin/development/Flutter_Project/life_app/build/ios`: `14G`
  - `/Users/yumin/Library/Developer/Xcode/DerivedData`: `2.1G`
  - `/var/folders/5h/1f0yff150ld49pp7ntdbl6l40000gn/T/flutter_tools.aQgjCK`: `143M`
- 삭제 대상 고정:
  - 1차 대상: `/Users/yumin/development/Flutter_Project/life_app/build/ios/*`
  - 2차 대상: `/Users/yumin/Library/Developer/Xcode/DerivedData/ModuleCache.noindex`
  - 3차 대상: `/var/folders/5h/1f0yff150ld49pp7ntdbl6l40000gn/T/flutter_tools.*`
  - 필요 시 추가 대상: small `Runner-*`, `Pods-*` under `/Users/yumin/Library/Developer/Xcode/DerivedData`
- 근거:
  - `build/ios`는 project-local build cache이고 현재 `14G`로 가장 큼
  - `DerivedData`는 현재 `ModuleCache.noindex 2.1G`가 대부분이며 재생성 가능함
  - Flutter temp result bundle도 재생성 가능한 임시 산출물임
  - 반면 `Pods/`, source tree, simulator app data는 이번 recovery 범위에 포함하지 않음
- 판정:
  - 삭제 범위는 iOS/Xcode 빌드 산출물로만 고정됨
  - 다음 단계는 이 범위만 실제 정리하고, 공간 회복 상태를 다시 측정하는 것임

## 2번 완료 반영

- 실행 범위:
  - `/Users/yumin/development/Flutter_Project/life_app/build/ios/*`
  - `/Users/yumin/Library/Developer/Xcode/DerivedData/ModuleCache.noindex`
  - `/var/folders/5h/1f0yff150ld49pp7ntdbl6l40000gn/T/flutter_tools.*`
- 실제 정리 결과:
  - project-local iOS build cache 7개 항목 삭제
    - `Debug-prod-iphonesimulator`
    - `Debug-dev-iphonesimulator`
    - `Debug-staging-iphonesimulator`
    - `Debug-iphonesimulator`
    - `iphonesimulator`
    - `framework_public_headers.fingerprint`
    - `pod_inputs.fingerprint`
  - Xcode `ModuleCache.noindex` 삭제
  - Flutter temp result bundle `flutter_tools.aQgjCK` 삭제
- 실행 후 상태:
  - `/Users/yumin/development/Flutter_Project/life_app/build/ios`는 유지되지만 child count는 `0`
  - `/Users/yumin/Library/Developer/Xcode/DerivedData/ModuleCache.noindex`는 더 이상 존재하지 않음
  - `/var/folders/5h/1f0yff150ld49pp7ntdbl6l40000gn/T/flutter_tools.*` 남은 항목 수는 `0`
- 범위 판단:
  - 이번 단계에서는 고정한 재생성 가능 산출물만 정리
  - `Pods/`, source tree, simulator app data, 문서 파일은 건드리지 않음
  - 디스크 공간 회복량 측정은 의도적으로 3번에서 분리 검증

## 3번 완료 반영

- 실행 근거:
  - `df -h / /Users/yumin/Library/Developer`
  - `du -sh /Users/yumin/development/Flutter_Project/life_app/build/ios /Users/yumin/Library/Developer/Xcode/DerivedData`
  - `ls -1d /var/folders/5h/1f0yff150ld49pp7ntdbl6l40000gn/T/flutter_tools.* | wc -l`
  - `du -sh /Users/yumin/Library/Developer/Xcode/DerivedData/* | sort -h | tail -n 10`
- 재검증 결과:
  - `/`와 `/System/Volumes/Data` 여유 공간이 `30Gi`에서 `46Gi`로 증가함
  - `/Users/yumin/development/Flutter_Project/life_app/build/ios`는 `0B`
  - `/Users/yumin/Library/Developer/Xcode/DerivedData`는 `30M`으로 감소함
  - `/var/folders/5h/1f0yff150ld49pp7ntdbl6l40000gn/T/flutter_tools.*` 남은 항목 수는 `0`
  - 현재 `DerivedData` 잔여 사용량은 `SymbolCache.noindex 18M`, `Runner-*` 수 MB 수준으로 작음
- 판정:
  - iOS build-space recovery는 build rerun에 필요한 headroom을 충분히 확보함
  - next step은 같은 iOS simulator build를 다시 실행해 `No space left on device`가 실제로 사라졌는지 확인하는 것임

## 4번 완료 반영

- 실행 근거:
  - `flutter build ios --debug --simulator --flavor prod -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`
  - `df -h / /Users/yumin/Library/Developer`
  - `rg -n "health-Swift\\.h|PRODUCT_MODULE_NAME = health|SWIFT_INSTALL_OBJC_HEADER|MODULEMAP_FILE = Headers/Public/health/health.modulemap" /Users/yumin/development/Flutter_Project/life_app/ios/Pods/Pods.xcodeproj/project.pbxproj /Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/HealthPlugin.m`
- rerun 결과:
  - internal `pod install`은 다시 정상 통과했고, Xcode build도 실제로 진행됨
  - 이전 first blocker였던 `No space left on device`는 재현되지 않음
  - 새 first blocker는 Xcode compile 단계의 `Lexical or Preprocessor Issue: 'health/health-Swift.h' file not found`임
  - 직접 오류 위치는 `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/HealthPlugin.m:1:8`
- 추가 근거:
  - plugin 소스는 `#import <health/health-Swift.h>`를 직접 사용함
  - `Pods.xcodeproj`의 `health` target은 `PRODUCT_MODULE_NAME = health`, `MODULEMAP_FILE = Headers/Public/health/health.modulemap`, `SWIFT_INSTALL_OBJC_HEADER = YES`를 가지고 있음
  - rerun 직후에도 디스크 여유 공간은 `/`와 `/System/Volumes/Data` 기준 `42Gi`로 유지되어, 이번 실패가 공간 부족 재발은 아님
- 판정:
  - build-space recovery는 실제로 효과가 있었고, `No space left on device` blocker는 해소됨
  - current first blocker는 iOS `health` pod의 generated Swift Objective-C header export 문제로 이동함
  - 다음 단계는 build 이후 launch rerun이 아니라, 이 새 code-level blocker를 문서에 반영하고 필요 시 별도 follow-up 범위를 잡는 것임

## 5번 완료 반영

- 실행 판정:
  - 이번 단계에서는 `flutter run` 또는 `xcrun simctl launch`를 실제 실행하지 않음
  - 이유는 build gate가 아직 Xcode compile 단계에서 `Lexical or Preprocessor Issue: 'health/health-Swift.h' file not found`로 차단되기 때문임
- 재판정 결과:
  - 현재 상태에서는 launch gate rerun 자체가 성립하지 않음
  - 따라서 baseline fallback `FBLPromises.framework` dyld crash는 `last known fallback blocker`로만 유지되고, 이번 턴에서는 새로 재판정하지 않음
- 근거:
  - `health-13.1.4` plugin의 `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/HealthPlugin.m`는 `#import <health/health-Swift.h>`를 직접 사용함
  - latest build rerun은 app bundle 생성 전 compile 단계에서 멈췄으므로 launch 가능한 산출물이 만들어지지 않음
- 판정:
  - 체크리스트 5번은 `launch rerun 불가`와 `FBLPromises 재판정 보류`를 결과로 완료 처리함
  - 다음 단계는 이 사실과 새 first blocker를 SSOT 문서에 동기화하는 것임

## 6번 완료 반영

- 동기화 대상:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-build-space-recovery-and-blocker-revalidation_checklist.md`
- 반영 내용:
  - 새 follow-up 문서 `2026-03-10_ui-productization-ios-build-space-recovery-and-blocker-revalidation_checklist.md` 연결 추가
  - current first blocker를 `No space left on device`에서 `health/health-Swift.h` generated header 누락으로 갱신
  - `copy-free materialization`과 build-space recovery로 해결된 blocker들, 그리고 `FBLPromises`를 `last known fallback blocker`로만 유지한다는 점을 SSOT 문구에 반영
  - launch rerun이 compile 단계 blocker 때문에 현재 성립하지 않는다는 점을 findings/status/checklist에 반영
- 범위 판단:
  - 이번 단계는 문서 동기화만 수행
  - 코드, Pod 설정, build/launch 재실행은 추가로 하지 않음

## 7번 완료 반영

- 셀프체크 기준:
  - 누락 요구사항:
    - 체크리스트 1~6의 실행 근거가 모두 문서에 남아 있음
    - build-space recovery 범위 고정, 산출물 정리, 공간 회복 재검증, build rerun, launch rerun 불가 판정, SSOT 동기화까지 순서대로 완료됨
  - 예외 처리/로직 위험:
    - persisted 코드 변경은 `ios/Podfile`의 `use_frameworks! :linkage => :static` 제거, `grpc` legacy helper 추가, `post_integrate` hook 유지, `FileUtils.cp(...)` 제거, `Pathname` 기반 symlink-only materialization 도입, 그리고 그에 따른 `ios/Podfile.lock` checksum 변경으로 제한됨
    - 이번 build-space recovery 트랙에서 source tree나 `Pods/`는 건드리지 않았고, 삭제한 것은 재생성 가능한 `build/ios`, `DerivedData/ModuleCache.noindex`, `flutter_tools.*`뿐임
    - 현재 남은 위험은 `health/health-Swift.h` compile blocker와 `FBLPromises` last known fallback blocker 재판정 필요로 축소됨
  - 보안 영향:
    - 권한, 인증, 네트워크 비밀값, 사용자 데이터 처리에는 영향 없음
  - 문서 일관성:
    - `refactor status`, `mobile QA findings`, `refactor checklist`, 현재 checklist가 모두 같은 first blocker 서술을 사용함
- 전문가 판단:
  - 이번 트랙의 핵심 성과는 환경 blocker였던 `No space left on device`를 제거하고, iOS first blocker를 실제 code-level compile issue인 `health/health-Swift.h file not found`까지 전진시킨 점임
  - launch rerun을 억지로 진행하지 않고 `실행 불가`로 닫은 판단도 맞음. 현재는 app bundle 생성 전 compile 단계에서 멈추므로 launch 결과를 새로 얻을 수 없음
  - 다음 실제 후속 작업은 `health` pod의 generated Swift Objective-C header export 문제를 다루는 새 범위를 열고, 그 이후에 baseline `FBLPromises.framework` fallback blocker를 다시 판정하는 것임
