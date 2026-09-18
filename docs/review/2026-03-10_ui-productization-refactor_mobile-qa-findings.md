# UI Productization Refactor Mobile QA Findings

- Status: Resolved
- Owner: Engineering / Design
- Last Updated: 2026-03-10
- Scope:
  - 2026-03-10 iOS simulator QA 실행 결과
  - 2026-03-10 Android emulator Tier 1, Tier 2~3 visual QA 실행 결과
  - 2026-03-10 Android platform/runtime follow-up rerun 결과
  - 2026-03-10 iOS launch blocker dedicated rerun 결과
  - 2026-03-10 iOS CocoaPods integration persistence follow-up 결과
  - 2026-03-10 iOS runtime linkage follow-up 결과
  - 2026-03-10 iOS gRPC modulemap build blocker follow-up 결과
  - 2026-03-10 iOS gRPC modulemap persistence follow-up 결과
  - 2026-03-10 iOS gRPC post-install copy failure follow-up 결과
  - 2026-03-10 iOS gRPC copy-free materialization follow-up 결과
  - 2026-03-10 iOS build-space recovery and blocker revalidation follow-up 결과
- Related:
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-execution_checklist.md`
  - `docs/review/2026-03-10_ui-productization-platform-followups_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-launch-blocker_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-cocoapods-integration-checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-fblpromises-runtime-linkage_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-build-blocker_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-persistence-fix_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-post-install-copy-failure-fix_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-copy-free-materialization-fix_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-build-space-recovery-and-blocker-revalidation_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-health-pod-generated-header-export-fix_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-firebasefirestoreinternal-linkage-fix_checklist.md`
  - `tool/ios_tier1_visual_qa_app.dart`
  - `tool/android_tier23_visual_qa_app.dart`

## 1. 목적

이 문서는 모바일 QA에서 실제로 재현된 문제만 추려서,
다음 단계의 좁은 수정 범위를 고정하기 위한 findings 문서입니다.

이번 단계에서는 다음 원칙을 적용합니다.

- 구조 리팩터링, 디자인 시스템 재정의, unrelated cleanup은 하지 않는다.
- 실제 simulator/emulator에서 재현된 문제만 다룬다.
- item 7에서는 즉시 수정 대상만 손댄다.
- iOS launch/runtime 문제처럼 visual polish 범위를 넘는 항목은 별도 추적으로 둔다.

## 2. 트리아지 요약

### 해결 완료 (item 7 + item 8 재검수 기준)

- F1. Android Timer DND dialog persistence
  - Tier 1 재검수에서 cross-screen modal persistence 미재현
- F2. Android Community compact-width infinite-width failure
  - full rerun / focused rerun 기준 infinite-width 미재현
- F3. Android Journal compact-width overflow
  - light/dark 재검수에서 overflow marker 미재현
- F4. Android Backup light-mode CTA overflow
  - light exact capture 기준 CTA overflow 미재현
- F5. Light-theme header/title contrast regression bundle
  - focused light capture 기준 readability 회복 확인
- F6. Android Account light compact-width overflow
  - final self-check rerun 기준 `account_light_en` overflow 미재현

### 플랫폼 후속 추적 결과

- B1. iOS simulator build/launch blocker
  - Status: Resolved in platform follow-up
  - `FirebaseFirestoreInternal` linkage blocker 해소 후 iOS simulator build/launch 복구 확인
  - `FBLPromises.framework` dyld crash도 final rerun에서 미재현

## 3. 해결 완료 항목 상세

### F1. Android Timer DND dialog persistence

- Status: Resolved in Android recheck
- Priority: P1
- Platform: Android
- Affected screens:
  - `timer_sleep_light_en`
  - `workout_light_en`
  - `account_light_en`
  - `home_dark_ko`
  - `timer_focus_dark_ko`
  - `timer_sleep_dark_ko`
  - `workout_dark_ko`
  - `account_dark_ko`
- Fix applied:
  - `lib/features/timer/timer_page.dart`
  - `lib/services/accessibility/timer_announcer.dart`
- Recheck result:
  - DND dialog는 Timer 시나리오 안에서만 표시됐고, 이후 Home/Workout/Account로 잔류하지 않았음

### F2. Android Community compact-width infinite-width failure

- Status: Resolved in Android recheck
- Priority: P1
- Platform: Android
- Affected screens:
  - `community_light_en`
  - `community_dark_ko`
- Fix applied:
  - `lib/features/community/widgets/community_engagement_card.dart`
- Recheck result:
  - full rerun / focused rerun stdout에서 community-specific layout error가 다시 보고되지 않았음
  - dark capture 기준 broken CTA-only state가 사라짐

### F3. Android Journal compact-width overflow

- Status: Resolved in Android recheck
- Priority: P1
- Platform: Android
- Affected screens:
  - `journal_light_en`
  - `journal_dark_ko`
- Fix applied:
  - `lib/features/journal/journal_page.dart`
  - `lib/features/journal/journal_page_sections.dart`
- Recheck result:
  - exact capture와 rerun stdout 기준 overflow marker가 재현되지 않았음

### F4. Android Backup light-mode CTA overflow

- Status: Resolved in Android recheck
- Priority: P1
- Platform: Android
- Affected screens:
  - `backup_light_en`
- Fix applied:
  - `lib/features/backup/backup_page.dart`
- Recheck result:
  - `backup_light_en` exact capture와 rerun stdout 기준 overflow가 다시 남지 않았음

### F5. Light-theme header/title contrast regression bundle

- Status: Resolved in Android recheck
- Priority: P2
- Platform: Android light mode
- Affected screens:
  - `cross_domain_light_en`
  - `wearable_light_en`
  - `paywall_light_en`
  - `schedule_light_en`
  - `onboarding_light_en`
- Fix applied:
  - `lib/features/stats/cross_domain_dashboard_sections.dart`
  - `lib/widgets/product_primitives.dart`
  - `lib/design/app_theme.dart`
  - `lib/features/schedule/schedule_page.dart`
  - `lib/features/onboarding/onboarding_page.dart`
- Recheck result:
  - exact light captures 기준 `Cross-domain`, `Wearable`, `Paywall`, `Schedule`, `Onboarding`의 title/header readability가 회복됨

## 4. 최종 추가 검증 및 플랫폼 후속 상태

### F6. Android Account light compact-width overflow

- Status: Resolved in final self-check
- Priority: P1
- Platform: Android
- Affected screens:
  - `account_light_en`
- Fix applied:
  - `lib/features/account/account_page.dart`
- Recheck result:
  - header row를 `Expanded + maxLines: 2 + ellipsis`로 보정한 뒤 Tier 1 harness 재실행 기준 `account_light_en` overflow가 재현되지 않았음
  - rerun stdout에서 `RenderFlex overflowed` 로그가 다시 남지 않았음

### B1. iOS simulator build/launch blocker

- Status: Resolved in platform follow-up
- Priority: P0
- Platform: iOS simulator
- Affected scope:
  - Tier 1 전체
  - Tier 2~3 전체
- Evidence:
  - build/install 이후 첫 프레임 전 종료
  - `launchd_sim`: `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`
  - `Runner.debug.dylib` 참조 후 `dyld(6) code:1`
  - dedicated rerun에서도 설치된 `Runner.app/Frameworks`에는 `App.framework`, `Flutter.framework`만 존재
  - `flutter run` 중 다시 수행된 `pod install` 이후 `Runner.xcodeproj/project.pbxproj`에서 `[CP] Embed Pods Frameworks` phase가 다시 사라짐
  - CocoaPods analyzer 기준 `Pods-Runner`는 `includes_frameworks?=false`, `includes_xcframeworks?=true`
  - `dynamic framework` 강제 전략은 `FirebaseAnalytics.xcframework` static binary 충돌로 `pod install` 단계에서 reject됨
  - baseline 복구 후 rerun에서도 설치된 `Runner.app/Frameworks`에는 `App.framework`, `Flutter.framework`만 있고 `Runner-2026-03-10-134433.ips`가 같은 dyld crash를 기록함
  - runtime linkage follow-up에서 `ios/Podfile`의 `use_frameworks! :linkage => :static` 제거 후 `Pods-Runner.debug-prod.xcconfig`의 pod link 입력이 `-framework` 중심에서 `-l` 중심으로 내려감
  - 그러나 fresh `flutter build ios --debug --simulator` / `flutter run`은 그 이전 단계에서 `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` 누락으로 실패함
  - `ios/Podfile`의 `post_install grpc shim` 추가 후 `pod install`을 다시 수행해도 실제 `ios/Pods/Headers/Private/grpc` 경로와 `gRPC-Core.modulemap` 파일은 생성되지 않음
  - 같은 follow-up의 fresh `flutter build ios --debug --simulator` / `flutter run`도 동일한 `gRPC-Core.modulemap` 누락으로 계속 실패함
  - persistence follow-up에서 `post_integrate`를 포함한 helper 전략으로 수동 `pod install` 기준 `ios/Pods/Headers/Private/grpc` symlink와 `gRPC-Core.modulemap` materialization은 성공함
  - 그러나 같은 전략으로 `flutter build ios --debug --simulator`를 다시 실행하면, 내부 `pod install`의 `post_install` 단계에서 `FileUtils.cp(...)`가 `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` 경로에서 실패하며 build가 중단됨
  - post-install copy failure follow-up에서 `ios/Podfile`의 `post_install` helper 호출을 제거한 뒤 manual `pod install`과 `flutter build ios --debug --simulator`를 다시 실행해도, 실패 지점은 `post_integrate`로 이동한 채 동일한 `FileUtils.cp(...)` copy failure가 재현됨
  - copy-free materialization follow-up에서 `ios/Podfile` helper의 `FileUtils.cp(...)`를 제거하고 `gRPC-Core.modulemap`를 상대 symlink로 재생성하도록 변경한 뒤, manual `pod install` 기준 legacy path와 modulemap symlink가 모두 정상 resolve됨
  - 같은 follow-up의 `flutter build ios --debug --simulator`는 이번에는 internal `pod install`을 통과하고 Xcode build 단계까지 진행했지만, `Could not write dependency graph ... because the volume "Macintosh HD" is out of space`, `unable to open output file ... .pcm: 'No space left on device'`, `NSPOSIXErrorDomain Code=28`로 중단됨
  - build 실패 시점 `/`와 `/System/Volumes/Data`의 남은 공간은 `116Mi`였고, failed `DerivedData/Runner-fqmwkjywtjvzhrbupfazvcrqhcdn`가 `30G`까지 커졌음
  - build-space recovery follow-up에서 재생성 가능한 iOS/Xcode build 산출물만 정리한 뒤 `/`와 `/System/Volumes/Data` 여유 공간이 `46Gi`까지 회복됐고, `No space left on device`는 rerun에서 재현되지 않았음
  - 같은 rerun의 새 first blocker는 `Lexical or Preprocessor Issue: 'health/health-Swift.h' file not found`였고, 직접 오류 위치는 `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/HealthPlugin.m:1:8`였음
  - health generated header export follow-up에서 `HealthPlugin.m` import fallback 수정 후 같은 compile blocker는 재현되지 않았음
  - 같은 rerun의 새 first blocker는 linker 단계의 `Framework 'FirebaseFirestoreInternal' not found`였고, Xcode summary는 `Linker command failed with exit code 1`로 종료됐음
  - FirebaseFirestoreInternal linkage follow-up에서 `post_integrate`로 Runner generated support files의 stale `weak_framework` / `.framework` embed 기대를 제거한 뒤 `flutter build ios --debug --simulator`가 정상 완료됐음
  - 같은 follow-up에서 `xcrun simctl launch`는 PID를 반환했고, `launchctl list`에서 `UIKitApplication:com.ymcompany.lifeapp`가 계속 남아 즉시 종료하지 않았음
  - final rerun의 `Runner.debug.dylib` `otool -L`에는 `@rpath/FBLPromises.framework/FBLPromises`가 더 이상 나타나지 않았음
- Likely targets:
  - Resolved
- Handling note:
  - visual polish 범위를 넘는 platform launch issue로 분류
  - item 7의 좁은 UI 수정 범위에는 포함하지 않음
  - 단순 `project.pbxproj` 수동 patch는 재실행 시 persistence되지 않아 불충분함
  - naive `dynamic framework` 강제 전략도 install 단계에서 reject돼 현재 해법이 아님
  - `copy-free materialization`으로 `grpc` helper blocker는 해소됐고, build-space recovery로 `No space left on device`도 제거됨
  - `HealthPlugin.m` import fallback 수정으로 `health-Swift.h` compile blocker도 해소됨
  - `FirebaseFirestoreInternal` linkage follow-up으로 build와 launch가 모두 복구됐고, iOS visual QA gate가 다시 열렸음

### B2. Android HealthPlugin runtime compatibility issue

- Status: Resolved in platform follow-up
- Priority: P2
- Platform: Android
- Affected scope:
  - Tier 1
  - Tier 2~3
- Fix applied:
  - `android/app/src/main/kotlin/com/ymcompany/lifeapp/MainActivity.kt`
  - `FlutterActivity -> FlutterFragmentActivity`
- Recheck result:
  - `health-13.1.4` plugin 요구사항 확인 후 host activity 상속을 `FlutterFragmentActivity`로 보정
  - Android light recheck harness 재실행 기준 `QA_SCENARIO`가 끝까지 진행됨
  - `adb logcat -d`에서 `MainActivity cannot be cast to androidx.activity.ComponentActivity`, `HealthPlugin`, `ClassCastException`, `FATAL EXCEPTION` 문자열이 재현되지 않았음
  - `pidof`와 `dumpsys activity activities` 기준 `com.ymcompany.lifeapp/.MainActivity`가 foreground `ResumedActivity` 상태를 유지함

## 5. 현재 열린 후속 범위

현재 문서 기준으로 열린 후속 범위는 아래 1개입니다.

1. iOS simulator build/launch blocker
