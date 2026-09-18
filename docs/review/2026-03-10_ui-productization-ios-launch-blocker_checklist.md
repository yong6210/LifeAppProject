Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS Simulator Launch Blocker Checklist

## 진행 체크리스트

- [완료] 1. iOS bundle/embed 경로와 pod integration 상태 재확인
- [완료] 2. `FBLPromises.framework` 미포함 원인 수정
- [완료] 3. iOS simulator launch gate 재검증
- [완료] 4. findings/status/checklist 문서 동기화
- [완료] 5. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-launch-blocker_plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-launch-blocker_context.md`
  - `docs/review/2026-03-10_ui-productization-ios-launch-blocker_checklist.md`
- Pod integration 확인:
  - `ios/Podfile`는 `use_frameworks! :linkage => :static` + `use_modular_headers!`를 사용 중
  - `Pods-Runner.debug-prod.xcconfig`의 `FRAMEWORK_SEARCH_PATHS`와 `OTHER_LDFLAGS`에는 `PromisesObjC/FBLPromises.framework`와 `-framework "FBLPromises"`가 포함됨
  - `Pods-Runner-frameworks.sh`는 `install_framework "${BUILT_PRODUCTS_DIR}/PromisesObjC/FBLPromises.framework"`를 포함함
  - `Pods-Runner-frameworks-Debug-prod-input-files.xcfilelist` / `output-files.xcfilelist`도 정상 존재함
- project/build phase 확인:
  - 현재 `ios/Runner.xcodeproj/project.pbxproj`의 `Runner` target build phases에는 `[CP] Embed Pods Frameworks`가 없음
  - 존재하는 phase는 `[CP] Check Pods Manifest.lock`, `Run Script`, `Sources`, `Frameworks`, `Resources`, `Embed Frameworks`, `Thin Binary`, `FlutterFire` scripts, `[CP] Copy Pods Resources`임
  - 따라서 pod frameworks embed를 수행하는 CocoaPods shell script phase가 다시 누락된 상태로 확인됨
- build settings / 산출물 확인:
  - `xcodebuild -showBuildSettings` 기준 `FRAMEWORK_SEARCH_PATHS`, `OTHER_LDFLAGS`, `PODS_CONFIGURATION_BUILD_DIR`, `LD_RUNPATH_SEARCH_PATHS`는 모두 `FBLPromises`를 link/runtime 대상으로 인식함
  - `build/ios/Debug-prod-iphonesimulator/PromisesObjC/FBLPromises.framework`는 실제로 생성됨
  - 하지만 `build/ios/Debug-prod-iphonesimulator/Runner.app/Frameworks`와 simulator 설치 앱 `Runner.app/Frameworks`에는 `App.framework`, `Flutter.framework`만 존재함
- 런타임 참조 확인:
  - 설치된 simulator app의 `Runner.debug.dylib`는 `@rpath/FBLPromises.framework/FBLPromises`와 다수의 Firebase dynamic frameworks를 직접 요구함
  - 실제 bundle에는 해당 frameworks가 없으므로 dyld crash가 발생하는 구조가 다시 확인됨
- 결론:
  - 현재 상태는 `framework 생성은 됨 -> link도 됨 -> app bundle embed만 빠짐`으로 좁혀짐
  - item 2에서는 `Runner` target의 `[CP] Embed Pods Frameworks` phase를 다시 복구하고, 왜 persistence되지 않았는지까지 함께 점검해야 함

## 2번 완료 반영

- 적용 수정:
  - `ios/Runner.xcodeproj/project.pbxproj`
  - `Runner` target build phases에 `[CP] Embed Pods Frameworks` shell script phase를 다시 추가
  - phase는 `Pods-Runner-frameworks-${CONFIGURATION}-input-files.xcfilelist`, `Pods-Runner-frameworks-${CONFIGURATION}-output-files.xcfilelist`, `Pods-Runner-frameworks.sh`를 사용하도록 연결
- 검증:
  - `plutil -lint ios/Runner.xcodeproj/project.pbxproj` -> `OK`
  - `rg` 기준 `[CP] Embed Pods Frameworks` reference와 definition이 모두 다시 존재함
  - `git diff --stat` 기준 이번 단계의 iOS 수정은 `project.pbxproj` 1건으로 제한됨
- 판단:
  - 현재 직접 원인인 `Runner` target의 CocoaPods frameworks embed phase 누락은 다시 복구됨
  - 다만 실제 simulator bundle에 framework copy가 반영되는지는 아직 미확인 상태이므로 item 3에서 새 build/install/launch로 재검증해야 함

## 3번 완료 반영

- 실행 근거:
  - `xcrun simctl uninstall booted com.ymcompany.lifeapp`
  - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - `xcrun simctl get_app_container booted com.ymcompany.lifeapp app`
  - `xcrun simctl launch booted com.ymcompany.lifeapp`
  - `grep -R "FBLPromises" ~/Library/Logs/DiagnosticReports`
- 확인 결과:
  - 새 install 이후 simulator app bundle은 `/Users/yumin/Library/Developer/CoreSimulator/Devices/F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7/data/Containers/Bundle/Application/BDD00197-F1B7-42FF-AFFA-46D0DEB4C4F8/Runner.app`
  - 해당 `Runner.app/Frameworks`에는 여전히 `App.framework`, `Flutter.framework`만 있고 `FBLPromises.framework`가 없음
  - `xcrun simctl launch booted com.ymcompany.lifeapp`는 `The process did launch, but has since exited or crashed.`로 실패
  - crash report `~/Library/Logs/DiagnosticReports/Runner-2026-03-10-132602.ips` / `Runner-2026-03-10-132508.ips`는 다시 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`와 `Runner.debug.dylib` 참조를 기록함
- 추가 발견:
  - 이번 `flutter run`은 다시 `pod install`을 수행했고, 이후 `ios/Runner.xcodeproj/project.pbxproj`에서 `[CP] Embed Pods Frameworks` phase 흔적이 다시 사라짐
  - 즉 item 2의 수동 phase 복구는 새 `pod install`에 의해 persistence되지 않았고, launch gate도 복구되지 않았음
- 결론:
  - iOS simulator launch blocker는 unresolved 상태 유지
  - 다음 단계는 단순 수동 phase 추가가 아니라 `pod install` 이후에도 유지되는 integration 경로로 문제를 고정해야 함

## 4번 완료 반영

- 동기화 대상:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
- 반영 결과:
  - refactor status 문서의 최신 검증 스냅샷과 잔여 백로그에 iOS dedicated rerun 결과를 추가
  - refactor checklist의 관련 문서와 후속 추적 이슈에 dedicated iOS blocker checklist를 연결
  - mobile QA findings의 `B1 iOS simulator launch blocker`에 `pod install` 후 embed phase가 다시 사라지는 현상과 dedicated rerun 근거를 추가
- 범위 판단:
  - 이번 단계는 문서 동기화만 수행
  - 코드 수정이나 추가 simulator 실행은 포함하지 않음

## 5번 완료 반영

- 셀프체크 기준:
  - 누락 요구사항: item 1~4의 실행/문서 반영이 모두 끝났는지 확인
  - 예외 처리/로직 위험: iOS blocker가 여전히 unresolved라는 점과 수동 patch 비지속성을 숨기지 않고 남겼는지 확인
  - 보안 영향: 이번 follow-up이 embed/build phase와 review 문서 외 권한, 인증, 민감 정보 처리에 영향을 주지 않는지 확인
  - 문서 일관성: refactor status / refactor checklist / mobile QA findings / iOS blocker checklist가 모두 같은 open issue 설명을 가지는지 확인
- 재검증:
  - `plutil -lint ios/Runner.xcodeproj/project.pbxproj` -> `OK`
  - `rg -n "\\[CP\\] Embed Pods Frameworks" ios/Runner.xcodeproj/project.pbxproj` -> no output
  - 현재 persisted 상태의 `project.pbxproj`에도 embed phase가 없다는 점이 문서 서술과 일치함
  - `git status --short` 기준 이 follow-up에서 남는 변경은 review 문서들뿐이며, `project.pbxproj`에는 지속된 수정이 남아 있지 않음
- 전문가 판단:
  - 발견한 핵심 문제는 `FBLPromises.framework` 미포함 자체보다 `pod install`이 수동 `project.pbxproj` 복구를 다시 지운다는 점임
  - 따라서 이번 시도는 blocker 해소에는 실패했지만, 문제를 `manual pbxproj patch로는 안 닫히는 CocoaPods integration issue`로 더 정확히 좁혔음
  - 다음 실제 수정은 새 체크리스트로 분리해 `pod install` 이후에도 유지되는 integration source`를 고치는 방향이어야 함
