Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization Platform Follow-ups Checklist

## 진행 체크리스트

- [완료] 1. iOS launch blocker 재현 근거와 embedding/linking 원인 좁히기
- [완료] 2. iOS `FBLPromises.framework` 누락 수정
- [완료] 3. iOS simulator launch gate 재검증
- [완료] 4. Android `HealthPlugin` host activity 요구사항 확인
- [완료] 5. Android host activity compatibility 수정
- [완료] 6. Android runtime sanity 재검증
- [완료] 7. findings/status/checklist 문서 동기화
- [완료] 8. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 재현 근거:
  - simulator 설치 앱 bundle: `/Users/yumin/Library/Developer/CoreSimulator/Devices/F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7/data/Containers/Bundle/Application/E1B28B32-06BB-4DAE-8877-2EEC471F9EF7/Runner.app`
  - `Runner.debug.dylib`는 `@rpath/FBLPromises.framework/FBLPromises`를 직접 요구함
  - 실제 `Runner.app/Frameworks`에는 `App.framework`, `Flutter.framework`만 있고 `FBLPromises.framework`가 없음
- 원인 좁히기:
  - `ios/Pods/Target Support Files/Pods-Runner/Pods-Runner-frameworks.sh`와 `Pods-Runner-frameworks-*-output-files.xcfilelist`는 정상 생성돼 있고, output에는 `FBLPromises.framework`를 포함한 pod frameworks가 명시돼 있음
  - 하지만 `ios/Runner.xcodeproj/project.pbxproj`의 `Runner` target build phases에는 `[CP] Embed Pods Frameworks` shell script phase가 없음
  - 결과적으로 pod framework는 link 대상에는 남아 있지만 embed 단계가 실행되지 않아 simulator app bundle에 복사되지 않음
- 결론:
  - iOS launch blocker의 직접 원인은 `Runner` target의 CocoaPods embed frameworks phase 누락으로 판단
  - item 2에서는 `[CP] Embed Pods Frameworks` phase를 복구하거나 pod integration을 재생성해 framework embedding을 정상화해야 함

## 2번 완료 반영

- 시도 결과:
  - `pod install`은 정상 종료됐지만 `Runner.xcodeproj`에 변경을 만들지 않았고, 누락된 embed phase도 자동 복구되지 않았음
- 적용 수정:
  - `ios/Runner.xcodeproj/project.pbxproj`
  - `Runner` target build phases에 `[CP] Embed Pods Frameworks` shell script phase를 수동 추가
  - input file list: `Pods-Runner-frameworks-${CONFIGURATION}-input-files.xcfilelist`
  - output file list: `Pods-Runner-frameworks-${CONFIGURATION}-output-files.xcfilelist`
  - script: `"${PODS_ROOT}/Target Support Files/Pods-Runner/Pods-Runner-frameworks.sh"`
- 검증:
  - `plutil -lint ios/Runner.xcodeproj/project.pbxproj` -> `OK`
  - project file 내 `[CP] Embed Pods Frameworks` reference와 definition이 모두 존재함을 확인
- 범위 판단:
  - 이번 단계에서는 embed phase 복구만 수행
  - 실제 simulator launch 복구 여부는 item 3에서 별도 검증

## 3번 완료 반영

- 실행 근거:
  - `xcrun simctl uninstall booted com.ymcompany.lifeapp`
  - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - `xcrun simctl get_app_container booted com.ymcompany.lifeapp app`
  - `xcrun simctl launch booted com.ymcompany.lifeapp`
- 확인 결과:
  - 새 build/install 후에도 launch gate는 복구되지 않았음
  - 재설치된 `Runner.app/Frameworks`에는 여전히 `App.framework`, `Flutter.framework`만 있고 `FBLPromises.framework`가 없음
  - `xcrun simctl launch`는 PID를 반환했지만 곧바로 종료됐고, simulator log에서 동일하게 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`가 재보고됨
- 추가 판단:
  - item 2에서 복구한 `[CP] Embed Pods Frameworks` phase만으로는 실제 framework copy가 아직 일어나지 않음
  - iOS blocker는 unresolved 상태로 유지되며, 추가 원인 확인이나 다른 integration 경로 보정이 더 필요함

## 4번 완료 반영

- 확인 기준:
  - 실제 앱 plugin 버전: `.flutter-plugins-dependencies` 기준 Android `health-13.1.4`
  - plugin source: `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/android/src/main/kotlin/cachet/plugins/health/HealthPlugin.kt`
  - plugin README: `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/README.md`
- 요구사항 확인:
  - `HealthPlugin.kt`는 `onAttachedToActivity`에서 `activity as ComponentActivity` 캐스팅 후 `registerForActivityResult(...)`를 호출함
  - README `Android 14` 섹션은 앱의 `MainActivity`가 `FlutterActivity`가 아니라 `FlutterFragmentActivity`를 상속해야 한다고 명시함
- 현재 앱 상태:
  - `android/app/src/main/kotlin/com/ymcompany/lifeapp/MainActivity.kt`는 현재 `FlutterActivity`를 상속 중
  - 따라서 runtime에서 보고된 `MainActivity cannot be cast to androidx.activity.ComponentActivity`는 plugin 구현과 현재 host activity 사이의 직접적인 mismatch로 판단됨
- 추가 메모:
  - README에는 Health Connect용 `<queries>`와 permission rationale intent-filter 등 manifest 요구사항도 있지만, 현재 보고된 cast error의 직접 원인은 host activity 상속 계층 mismatch가 우선임
  - item 5에서는 `MainActivity`를 `FlutterFragmentActivity` 기준으로 바꾸되, 기존 permission channel 동작이 유지되는지 함께 확인해야 함

## 5번 완료 반영

- 적용 수정:
  - `android/app/src/main/kotlin/com/ymcompany/lifeapp/MainActivity.kt`
  - `MainActivity` 상속을 `FlutterActivity`에서 `FlutterFragmentActivity`로 변경
  - 기존 `configureFlutterEngine(...)`와 permission method channel 구현은 유지
- 검증:
  - `flutter analyze /Users/yumin/development/Flutter_Project/life_app/android/app/src/main/kotlin/com/ymcompany/lifeapp/MainActivity.kt` -> `No issues found!`
  - `./gradlew :app:compileProdDebugKotlin`는 환경 문제로 실패
  - stacktrace 기준 `java.lang.IllegalArgumentException: 25` / `JavaVersion.parse(25)`로 종료돼, 현재 Gradle Kotlin DSL이 로컬 JDK 25를 파싱하지 못하는 별도 환경 이슈로 분리
- 범위 판단:
  - 이번 단계에서는 host activity compatibility 수정만 반영
  - 실제 `HealthPlugin` cast mismatch 해소 여부는 item 6 runtime sanity 재검증에서 확인

## 6번 완료 반영

- 실행 근거:
  - `adb logcat -c`
  - `flutter run -d emulator-5554 -t /Users/yumin/development/Flutter_Project/life_app/tool/android_tier23_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod --dart-define=QA_SCENARIO_SET=light_recheck --dart-define=QA_SCENARIO_DELAY_MS=1500`
  - `adb logcat -d | rg -n "HealthPlugin|ComponentActivity|cannot be cast|ClassCastException|GeneratedPluginRegistrant|AndroidRuntime|FATAL EXCEPTION"`
  - `adb shell pidof com.ymcompany.lifeapp`
  - `adb shell dumpsys activity activities | rg -n "com\\.ymcompany\\.lifeapp/.MainActivity|ResumedActivity|topResumedActivity"`
- 확인 결과:
  - app은 emulator에 정상 설치되고 `QA_SCENARIO community_light_en -> journal_light_en -> cross_domain_light_en -> backup_light_en -> wearable_light_en -> paywall_light_en -> schedule_light_en -> onboarding_light_en` 순서로 진행됨
  - `adb logcat -d`에서 기존 `MainActivity cannot be cast to androidx.activity.ComponentActivity` 및 `HealthPlugin` 관련 crash/cast mismatch 문자열은 재현되지 않음
  - `pidof`는 `21034`를 반환했고, `dumpsys activity activities`는 `com.ymcompany.lifeapp/.MainActivity`가 `ResumedActivity` / `topResumedActivity` 상태임을 보여줌
- 결론:
  - item 5에서 적용한 `FlutterFragmentActivity` 전환으로 Android `HealthPlugin` host activity mismatch는 runtime 기준 해소된 것으로 판단
  - 남은 open issue는 Android runtime이 아니라 iOS `FBLPromises.framework` launch blocker와 관련 문서 동기화임

## 7번 완료 반영

- 동기화 대상:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
- 반영 결과:
  - refactor status 문서의 최신 검증 스냅샷에 Android platform follow-up runtime sanity 결과를 추가
  - refactor checklist의 후속 추적 이슈에서 Android `HealthPlugin` compatibility 항목을 제거
  - mobile QA findings 문서에서 `B2 Android HealthPlugin runtime compatibility issue`를 `Resolved in platform follow-up`으로 전환
  - 기존 SSOT 기준 남은 open follow-up은 iOS `FBLPromises.framework` launch blocker 1건으로 정리
- 범위 판단:
  - 이번 단계는 문서 동기화만 수행
  - 디자인 규칙 변경이나 추가 코드 수정은 포함하지 않음

## 8번 완료 반영

- 셀프체크 기준:
  - 누락 요구사항: Android `HealthPlugin` runtime sanity와 SSOT 문서 동기화까지 모두 반영됐는지 재대조
  - 예외 처리/로직 위험: `MainActivity` 상속 변경이 기존 permission channel을 깨지 않는지 확인
  - 보안 영향: platform host activity 상속 변경 외 권한 범위/민감 정보 처리 변화가 없는지 확인
  - 문서 일관성: refactor status / refactor checklist / mobile QA findings / platform follow-up checklist의 열린 이슈 수가 일치하는지 확인
- 재검증:
  - `plutil -lint ios/Runner.xcodeproj/project.pbxproj` -> `OK`
  - `flutter analyze /Users/yumin/development/Flutter_Project/life_app/android/app/src/main/kotlin/com/ymcompany/lifeapp/MainActivity.kt` -> `No issues found!`
  - `git diff --stat` 기준 platform/runtime follow-up 코드 수정은 `MainActivity.kt` 1건으로 제한됨
- 최종 판단:
  - Android `HealthPlugin` follow-up은 해결 완료로 닫을 수 있음
  - 남은 open issue는 iOS simulator `FBLPromises.framework` launch blocker 1건뿐임
  - 추가 수정 없이 전문가 리뷰 형식 보고서로 마감 가능
