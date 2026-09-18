Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS CocoaPods Integration Persistence Fix Checklist

## 진행 체크리스트

- [완료] 1. `pod install` 이후 phase가 사라지는 integration source 식별
- [완료] 2. 지속 가능한 CocoaPods integration 수정 적용
- [완료] 3. `pod install` 재실행 후 phase persistence 확인
- [완료] 4. iOS simulator launch gate 재검증
- [완료] 5. findings/status/checklist 문서 동기화
- [완료] 6. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-cocoapods-integration-plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-cocoapods-integration-context.md`
  - `docs/review/2026-03-10_ui-productization-ios-cocoapods-integration-checklist.md`
- Podfile / target build type 확인:
  - `ios/Podfile`는 `use_frameworks! :linkage => :static` + `use_modular_headers!`를 사용 중
  - CocoaPods analyzer 기준 `Runner` target definition은 `uses_frameworks?=true`, `build_type=static framework`, `linkage=static`, `packaging=framework`
- CocoaPods integration source 확인:
  - `cocoapods-1.16.2/lib/cocoapods/installer/user_project_integrator/target_integrator.rb`의 `add_embed_frameworks_script_phase`는 `target.includes_frameworks?` 또는 `dynamic xcframework`가 없으면 `[CP] Embed Pods Frameworks` phase를 삭제함
  - 실제 analyzer 결과에서 aggregate target `Pods-Runner`는 `includes_frameworks?=false`, `includes_xcframeworks?=true`
  - `framework_paths_by_config`는 모든 config에서 `0`, `xcframeworks_by_config`는 모든 config에서 `5`
- xcframework / pod target 성격 확인:
  - aggregate target의 xcframework 5개는 `FirebaseAnalytics`, `GoogleAdsOnDeviceConversion`, `GoogleAppMeasurement`, `GoogleAppMeasurementIdentitySupport`, `isar`이며 build type은 전부 `static`
  - `PromisesObjC` pod target도 `build_type=static framework`, `static_framework=true`, `dynamic_framework=false`
  - 실제 `build/ios/Debug-prod-iphonesimulator/PromisesObjC/FBLPromises.framework/FBLPromises`는 `otool` 기준 dynamic dylib가 아니라 static archive
- 결론:
  - `pod install`이 phase를 지우는 직접 source는 CocoaPods `TargetIntegrator.add_embed_frameworks_script_phase`의 삭제 조건임
  - 그 조건이 발동하는 이유는 현재 Podfile integration이 `static framework`로 계산되어 aggregate target에 `framework_paths`가 없고, xcframework들도 dynamic이 아니기 때문임
  - 따라서 다음 단계는 `pbxproj` 수동 패치가 아니라 `Podfile` 또는 `post_install`에서 CocoaPods가 유지하는 integration source를 바꾸는 방향이어야 함

## 2번 완료 반영

- 적용 수정:
  - `ios/Podfile`
  - `use_frameworks! :linkage => :static`를 `use_frameworks!`로 변경
  - `pre_install` hook을 추가해 `build_as_static_framework?`로 계산되는 pod targets를 `Pod::BuildType.dynamic_framework`로 강제
- 수정 의도:
  - CocoaPods analyzer가 aggregate target `Pods-Runner`를 `includes_frameworks?=true`로 계산하게 만들어 `[CP] Embed Pods Frameworks` phase 삭제 조건을 피하도록 함
  - `pbxproj` 수동 patch가 아니라 `pod install`이 다시 돌아도 유지되는 integration source를 직접 변경
- 검증:
  - `ruby -c ios/Podfile` -> `Syntax OK`
  - `git diff --stat` 기준 이번 단계의 수정은 `ios/Podfile` 1건으로 제한됨
- 판단:
  - 이번 단계는 지속 가능한 integration source 수정만 반영
  - 실제 `pod install` 결과와 phase persistence, simulator launch 회복 여부는 item 3~4에서 검증해야 함

## 3번 완료 반영

- 실행 근거:
  - `pod install`
  - `rg -n "\\[CP\\] Embed Pods Frameworks" ios/Runner.xcodeproj/project.pbxproj`
  - `git diff --stat -- ios/Podfile ios/Runner.xcodeproj/project.pbxproj ios/Podfile.lock`
- 확인 결과:
  - item 2의 `dynamic framework` 강제 전략으로 `pod install`을 실행하면 dependency analysis 이후 다음 오류로 즉시 실패:
  - `[!] The 'Pods-Runner' target has transitive dependencies that include statically linked binaries: (Pods/FirebaseAnalytics/Frameworks/FirebaseAnalytics.xcframework)`
  - self-check에서 실패한 Podfile 전략을 baseline으로 되돌린 뒤 `pod install`을 다시 실행하면 `Pod installation complete!`로 정상 종료됨
  - baseline으로 복구된 persisted 상태에서도 `Runner.xcodeproj/project.pbxproj`에는 `[CP] Embed Pods Frameworks` phase가 여전히 없음
  - `git diff --stat` 기준 현재 지속된 변경은 `ios/Podfile`, `ios/Runner.xcodeproj/project.pbxproj`, `ios/Podfile.lock` 모두 없음
- 결론:
  - item 2의 `dynamic framework` 강제 전략은 FirebaseAnalytics static xcframework와 직접 충돌해 reject됨
  - 현재 persisted baseline은 install 가능하지만 CocoaPods가 여전히 embed phase를 생성하지 않는 상태
  - 따라서 item 4 `iOS simulator launch gate 재검증`은 새 전략 없이 반복하면 같은 실패를 재확인하는 수준이고, 실제 다음 수정은 integration 전략을 다시 좁히는 쪽이어야 함

## 4번 완료 반영

- 실행 근거:
  - `xcrun simctl uninstall booted com.ymcompany.lifeapp`
  - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - `xcrun simctl get_app_container booted com.ymcompany.lifeapp app`
  - `xcrun simctl launch booted com.ymcompany.lifeapp`
  - `grep -R "FBLPromises" ~/Library/Logs/DiagnosticReports`
  - `xcrun simctl spawn booted launchctl list | rg -n "com\\.ymcompany\\.lifeapp|Runner"`
- 확인 결과:
  - baseline `Podfile`로 돌아간 상태에서도 `flutter run`은 다시 `pod install`과 Xcode build를 정상 완료함
  - 새 install bundle `/Users/yumin/Library/Developer/CoreSimulator/Devices/F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7/data/Containers/Bundle/Application/C11A9598-6D84-4E84-97B5-7B525C5FF666/Runner.app/Frameworks`에는 여전히 `App.framework`, `Flutter.framework`만 존재함
  - `xcrun simctl launch booted com.ymcompany.lifeapp`는 PID `88069`를 반환했지만, 직후 생성된 `Runner-2026-03-10-134433.ips`는 다시 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`를 기록함
  - `launchctl list`에도 `com.ymcompany.lifeapp` / `Runner` 항목이 남지 않아 프로세스가 지속 실행되지 않았음
- 결론:
  - baseline persisted 상태에서 iOS simulator launch gate는 여전히 unresolved
  - 현재 checkpoint에서는 `Podfile` baseline 복구만 확인됐고, blocker 자체는 전혀 줄지 않았음

## 5번 완료 반영

- 동기화 대상:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
- 반영 결과:
  - refactor status 문서에 CocoaPods integration persistence follow-up의 analyzer 결과, 실패한 dynamic strategy, baseline rerun 결과를 추가
  - refactor checklist의 관련 문서와 후속 추적 이슈에 integration checklist를 연결
  - mobile QA findings의 `B1`에 static Firebase xcframework 충돌과 baseline rerun 결과를 추가
- 범위 판단:
  - 이번 단계는 문서 동기화만 수행
  - 코드 수정이나 추가 simulator 실행은 포함하지 않음

## 6번 완료 반영

- 셀프체크 결과:
  - 누락 요구사항 없음. integration source 식별, 지속 가능한 수정 시도, `pod install` 재검증, simulator launch gate 재검증, SSOT 문서 동기화를 모두 체크리스트 순서대로 수행함
  - 예외 처리 및 로직 위험은 새로 추가하지 않음. item 2의 dynamic forcing 전략이 `FirebaseAnalytics.xcframework` static binary와 충돌하자 즉시 baseline으로 되돌려 persisted code risk를 남기지 않았음
  - 보안 영향 없음. 이번 트랙은 `Podfile` 실험과 문서 업데이트만 다뤘고 네트워크, 인증, 개인정보 처리 로직은 수정하지 않았음
- 최종 검증:
  - `ruby -c ios/Podfile` -> `Syntax OK`
  - `plutil -lint ios/Runner.xcodeproj/project.pbxproj` -> `OK`
  - `git diff --stat -- ios/Podfile ios/Runner.xcodeproj/project.pbxproj ios/Podfile.lock docs/review/2026-03-10_ui-productization-ios-cocoapods-integration-checklist.md` -> persisted code diff 없음
  - `git status --short -- .../2026-03-10_ui-productization-ios-cocoapods-integration-checklist.md` -> 본 checklist 문서는 신규 문서로 untracked 상태
- 전문가 판단:
  - 현재 blocker는 `FBLPromises.framework` 누락 그 자체보다, CocoaPods가 현재 static integration 계산 결과에 따라 `[CP] Embed Pods Frameworks` phase를 의도적으로 생성하지 않는 구조 문제로 정리됨
  - `use_frameworks!` + dynamic forcing 전략은 `FirebaseAnalytics` static xcframework 제약 때문에 바로 reject되므로, 같은 접근을 반복하는 것은 실익이 낮음
  - 이 트랙은 blocker 해소에는 실패했지만 원인 범위를 `CocoaPods static integration vs simulator runtime expectation mismatch`까지 줄였고, 다음 액션은 새 전략으로 다시 계획서를 세워야 함
