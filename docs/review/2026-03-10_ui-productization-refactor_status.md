# UI Productization Refactor Status

- Status: Completed (Closed)
- Owner: Engineering / Design
- Last Updated: 2026-03-10
- Related:
  - `docs/design_review.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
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
  - `docs/review/2026-03-04_spaghetti-ui_update_log.md`
  - `docs/review/2026-03-04_spaghetti-ui_checklist.md`

## 1. 목적

이번 트랙의 목적은 다음 3가지를 동시에 달성하는 것이었습니다.

1. 화면 인상을 `다크 데모`에서 `시장형 제품 UI`로 끌어올린다.
2. 화면/모달/에러/빈 상태가 제각각이던 시각 문법을 공통 규칙으로 수렴시킨다.
3. 대형 파일과 중복 UI 코드를 줄여 다음 수정에서 다시 스파게티화되는 것을 막는다.

## 2. 고정된 디자인 가드레일

- 브랜드 색상은 2개만 사용한다.
  - Main: `#3D5A80`
  - Secondary: `#98C1D9`
- 나머지는 흰색/검은색/회색 계열로 채운다.
- 페이지 전체 그라데이션, 과한 글래스 효과, 다중 accent color 사용은 줄이고
  `hero 1개 + neutral surface + 명확한 CTA` 구조로 정리한다.
- 데스크톱에서는 콘텐츠 최대 폭을 제한해 과도한 가로 확장을 막는다.

## 3. 공통 UI 기반 정리

새 공통 위젯/패턴을 도입해 화면별 직접 스타일링을 줄였습니다.

- 공통 프레임
  - `lib/widgets/page_frame.dart`
- 공통 표면
  - `lib/widgets/glass_card.dart`
- 공통 탭바
  - `lib/widgets/ios_tab_bar.dart`
- 공통 프리미티브
  - `lib/widgets/product_primitives.dart`
  - `AppSectionHeader`
  - `AppStatusBadge`
  - `AppInfoBanner`
  - `AppIconBadge`
  - `AppFeedbackCard`
  - `showAppMessageSnackBar(...)`

이 기준으로 아래 4개 축을 정리했습니다.

- 섹션 헤더 문법 통일
- 상태 배지 문법 통일
- empty/error/info feedback 통일
- snackbar 메시지 경로 통일

## 4. 화면별 적용 범위

### 4-1. 메인 화면군

- Home
  - `lib/features/home/home_dashboard.dart`
  - `lib/features/home/home_dashboard_sections.dart`
- More
  - `lib/features/more/more_page.dart`
- Account
  - `lib/features/account/account_page.dart`
  - `lib/features/account/account_page_sections.dart`
- Backup
  - `lib/features/backup/backup_page.dart`
- Journal
  - `lib/features/journal/journal_page.dart`
  - `lib/features/journal/journal_page_sections.dart`
- Stats
  - `lib/features/stats/stats_page.dart`
  - `lib/features/stats/stats_page_sections.dart`
- Cross-domain analytics
  - `lib/features/stats/cross_domain_dashboard_page.dart`
  - `lib/features/stats/cross_domain_dashboard_sections.dart`
- Community
  - `lib/features/community/community_challenges_page.dart`
  - `lib/features/community/widgets/community_challenge_card.dart`
  - `lib/features/community/widgets/community_engagement_card.dart`
  - `lib/features/community/widgets/community_create_challenge_sheet.dart`
  - `lib/features/community/widgets/community_join_challenge_sheet.dart`
- Life Buddy
  - `lib/features/life_buddy/life_buddy_page.dart`
  - `lib/features/life_buddy/life_buddy_sections.dart`
- Schedule
  - `lib/features/schedule/schedule_page.dart`
- Wearable
  - `lib/features/wearable/wearable_insights_page.dart`
- Paywall
  - `lib/features/subscription/paywall_page.dart`

### 4-2. Timer / Sleep / Workout 상세 흐름

- Timer main
  - `lib/features/timer/timer_page.dart`
  - `lib/features/timer/timer_page_support.dart`
  - `lib/features/timer/timer_page_quick_cards.dart`
  - `lib/features/timer/timer_page_status_cards_core.dart`
  - `lib/features/timer/timer_page_sleep_tools.dart`
  - `lib/features/timer/timer_page_preset_editor.dart`
  - `lib/features/timer/timer_page_desktop.dart`
- Legacy timer
  - `lib/features/timer/figma_timer_tab.dart`
  - `lib/features/timer/figma_timer_tab_sections.dart`
- Legacy sleep
  - `lib/features/sleep/figma_sleep_tab.dart`
  - `lib/features/sleep/figma_sleep_tab_sections.dart`
- Legacy workout
  - `lib/features/workout/figma_workout_tab.dart`
  - `lib/features/workout/figma_workout_tab_sections.dart`
- Workout navigator
  - `lib/features/workout/workout_navigator_page.dart`
- Sleep routine / timer sub-sheets
  - `lib/features/timer/sleep_routine_builder_sheet.dart`
  - `lib/features/timer/timer_init_dialog.dart`

## 5. 구조 리팩터링 결과

큰 파일을 `state/조합`과 `sections/rendering`으로 분리했습니다.

- Home 분리 완료
- Life Buddy 분리 완료
- Timer main 분리 완료
- Account 분리 완료
- Journal 분리 완료
- Stats 분리 완료
- Cross-domain analytics 분리 완료
- Legacy sleep/timer/workout 분리 완료

핵심 효과:

- 메인 파일이 화면 조합과 상태 흐름에 집중하게 됨
- 세부 렌더링은 별도 파일에서 관리
- 수정 범위 예측이 쉬워지고 회귀 리스크가 내려감

## 6. 상호작용/피드백 정리

### 6-1. Snackbar 경로 통일

아래 영역의 로컬 `ScaffoldMessenger` 구현을 공통 helper로 수렴했습니다.

- Account
- Backup
- Wearable
- Paywall
- Journal
- Cross-domain analytics
- Life Buddy
- Timer
- Sleep legacy
- Workout legacy
- Community
- Onboarding
- Schedule
- Legacy home

### 6-2. Dialog / Bottom Sheet 제품화

기본 `AlertDialog` 또는 plain bottom sheet를 제품 문법으로 정리했습니다.

- Timer DND prompt
- Timer preset editor
- Timer init dialog
- Legacy timer direct input dialog
- Sleep routine builder sheet
- Workout offline summary sheet
- Sleep smart alarm edit sheet
- Community create/join sheet
- Account info sheets
- Account delete confirm dialog

공통 패턴:

- `Dialog/BottomSheet + GlassCard`
- `AppSectionHeader`
- `AppIconBadge`
- 필요 시 `AppInfoBanner` 또는 `AppFeedbackCard`

## 7. Empty / Error / Info 상태 정리

아래 영역의 빈 상태/에러 상태를 공통 피드백 카드로 수렴했습니다.

- Community list empty/error
- Community create sheet template load error
- Journal timeline empty/error
- Journal calendar error
- Journal detail empty
- Journal recap empty
- Stats highlight empty
- Stats trend empty
- Stats totals/trend error
- Cross-domain analytics empty/error
- Backup settings/history empty/error
- Wearable top-level error

## 8. 색상 규칙 정리 결과

기존에 화면별로 섞여 있던 accent color를 걷어냈습니다.

- 제거/축소 대상 예시
  - `teal`
  - `coral`
  - `electricViolet`
  - `eucalyptus`
  - `lime`
  - 임의 `tertiary` 강조 사용
- 현재 원칙
  - 핵심 활동/CTA: `brandPrimary`
  - 보조 강조/상태: `brandSecondary`
  - 나머지 메타 정보/보조 차트/중립 상태: neutral

특히 다음 화면에서 규칙 위반 정리를 강하게 적용했습니다.

- `lib/features/home/figma_home_dashboard.dart`
- `lib/features/stats/stats_page_sections.dart`
- `lib/features/stats/cross_domain_dashboard_sections.dart`
- `lib/features/timer/*`
- `lib/features/sleep/*`
- `lib/features/workout/*`

## 9. 검증 상태

### 9-1. 반복 검증 기준

이번 트랙에서는 변경 단위마다 아래 검증을 반복했습니다.

- `flutter analyze` 대상 파일 기준 분석
- `flutter build macos --debug --flavor prod --dart-define=FLAVOR=prod`

### 9-2. 최신 검증 스냅샷

- `cross-domain` 정리 이후:
  - `flutter analyze lib/features/stats/cross_domain_dashboard_page.dart lib/features/stats/cross_domain_dashboard_sections.dart`
  - 통과
- `journal` 잔여 표면 정리 이후:
  - `flutter analyze lib/features/journal/journal_page.dart lib/features/journal/journal_page_sections.dart`
  - 통과
- 최신 macOS debug prod build:
  - 통과
- `item 7` 좁은 UI 수정 이후:
  - `flutter analyze lib/features/timer/timer_page.dart lib/features/community/widgets/community_engagement_card.dart lib/features/journal/journal_page.dart lib/features/journal/journal_page_sections.dart lib/features/backup/backup_page.dart lib/design/app_theme.dart lib/widgets/product_primitives.dart lib/features/stats/cross_domain_dashboard_sections.dart lib/features/schedule/schedule_page.dart lib/features/onboarding/onboarding_page.dart`
  - 통과
- `item 8` 재검수 보정 이후:
  - `flutter analyze lib/features/timer/timer_page.dart lib/services/accessibility/timer_announcer.dart tool/android_tier23_visual_qa_app.dart`
  - 통과
- `item 10` final self-check 이후:
  - `flutter analyze lib/features/account/account_page.dart`
  - 통과
  - Android Tier 1 `account_light_en` rerun 기준 compact-width overflow 미재현
- Android platform follow-up runtime sanity 이후:
  - `flutter run -d emulator-5554 -t /Users/yumin/development/Flutter_Project/life_app/tool/android_tier23_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod --dart-define=QA_SCENARIO_SET=light_recheck --dart-define=QA_SCENARIO_DELAY_MS=1500`
  - `adb logcat -d | rg -n "HealthPlugin|ComponentActivity|cannot be cast|ClassCastException|GeneratedPluginRegistrant|AndroidRuntime|FATAL EXCEPTION"`
  - light recheck scenario 진행 확인
  - Android `HealthPlugin` cast mismatch 미재현
- iOS launch blocker dedicated follow-up 이후:
  - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - 새 install bundle `Runner.app/Frameworks`에도 `App.framework`, `Flutter.framework`만 존재
  - `xcrun simctl launch booted com.ymcompany.lifeapp`는 여전히 crash
  - `Runner-2026-03-10-132602.ips` / `Runner-2026-03-10-132508.ips` 기준 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises` 재확인
  - `flutter run` 중 다시 수행된 `pod install` 이후 `Runner.xcodeproj/project.pbxproj`에서 `[CP] Embed Pods Frameworks` phase가 다시 사라짐
- iOS CocoaPods integration persistence follow-up 이후:
  - CocoaPods analyzer 기준 `Pods-Runner` aggregate target은 `includes_frameworks?=false`, `includes_xcframeworks?=true`
  - `PromisesObjC`와 Firebase pods는 `static framework`로 계산되고, `FBLPromises.framework/FBLPromises` 산출물도 static archive
  - `dynamic framework` 강제 Podfile 전략은 `FirebaseAnalytics.xcframework` static binary 충돌로 `pod install` 단계에서 reject됨
  - 실패 전략을 baseline으로 되돌린 뒤 `pod install`은 다시 정상 완료되지만, persisted `Runner.xcodeproj/project.pbxproj`에는 여전히 `[CP] Embed Pods Frameworks` phase가 없음
  - baseline rerun에서도 새 install bundle `Runner.app/Frameworks`에는 `App.framework`, `Flutter.framework`만 존재하고 `Runner-2026-03-10-134433.ips` 기준 동일한 `FBLPromises.framework` dyld crash가 재현됨
- iOS runtime linkage follow-up 이후:
  - `ios/Podfile`에서 `use_frameworks! :linkage => :static` 제거
  - 새 `Pods-Runner.debug-prod.xcconfig`에서 pod link 입력이 `-framework "FBLPromises"` 중심에서 `-l"PromisesObjC"`, `-l"FirebaseAuth"` 같은 library 스타일로 변경됨
  - 그러나 fresh `flutter build ios --debug --simulator`와 `flutter run`은 `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` 누락으로 Xcode build 단계에서 실패함
  - 따라서 현재 iOS simulator gate의 선행 blocker는 `gRPC-Core.modulemap` build failure이고, baseline 경로에서는 여전히 `FBLPromises.framework` dyld crash가 남아 있음
- iOS gRPC modulemap build blocker follow-up 이후:
  - `ios/Podfile`의 `post_install`에 legacy `grpc` path shim을 추가했지만, `pod install` 후 실제 `ios/Pods/Headers/Private/grpc` 경로는 생성되지 않음
  - fresh `flutter build ios --debug --simulator`와 `flutter run`은 동일한 `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` 누락 오류로 다시 실패함
  - 따라서 현재 iOS simulator gate의 first blocker는 여전히 `gRPC-Core.modulemap` build failure이고, baseline fallback 경로의 `FBLPromises.framework` dyld crash는 후행 blocker로 남아 있음
- iOS gRPC modulemap persistence follow-up 이후:
  - `ios/Podfile`에 `materialize_grpc_legacy_private_headers(installer)` helper와 `post_integrate` 재시도를 추가함
  - 수동 `pod install` 기준 `ios/Pods/Headers/Private/grpc -> ios/Pods/Headers/Private/gRPC-Core/grpc` symlink와 `gRPC-Core.modulemap` materialization은 실제로 성공함
  - 그러나 `flutter build ios --debug --simulator`가 내부에서 다시 수행한 `pod install`에서는 `post_install`의 `FileUtils.cp(...)`가 `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` 경로에서 실패하며 build가 중단됨
  - 따라서 현재 iOS simulator gate의 first blocker는 `missing modulemap` 자체가 아니라 `flutter build` 경로의 internal `pod install`에서 재현되는 `post_install` copy failure이고, baseline fallback 경로의 `FBLPromises.framework` dyld crash는 여전히 후행 blocker로 남아 있음
- iOS gRPC post-install copy failure follow-up 이후:
  - `ios/Podfile`에서 `post_install`의 `materialize_grpc_legacy_private_headers(installer)` 호출을 제거하고, legacy path 복원은 `post_integrate`에만 남김
  - manual `pod install`과 `flutter build ios --debug --simulator` 모두 `post_install`은 통과함
  - 그러나 두 경로 모두 `post_integrate`의 `FileUtils.cp(...)`가 `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap` 경로에서 실패하며 중단됨
  - 따라서 현재 iOS simulator gate의 first blocker는 `internal pod install` `post_integrate` hook에서 재현되는 copy failure이고, baseline fallback 경로의 `FBLPromises.framework` dyld crash는 여전히 후행 blocker로 남아 있음
- iOS gRPC copy-free materialization follow-up 이후:
  - `ios/Podfile` helper에서 `FileUtils.cp(...)`를 제거하고, `gRPC-Core.modulemap`를 source modulemap으로 향하는 상대 symlink로 재생성하도록 변경함
  - manual `pod install` 기준 `ios/Pods/Headers/Private/grpc` legacy symlink와 `ios/Pods/Headers/Private/gRPC-Core/grpc/gRPC-Core.modulemap` symlink가 모두 정상 resolve됨
  - `flutter build ios --debug --simulator` 경로의 internal `pod install`도 이번에는 정상 통과했고, 기존 `post_integrate` copy failure는 재현되지 않음
  - 그러나 build는 Xcode 단계에서 `No space left on device`로 중단됨
  - build 실패 시점 `/`와 `/System/Volumes/Data`의 남은 공간은 `116Mi`였고, failed `DerivedData/Runner-fqmwkjywtjvzhrbupfazvcrqhcdn`는 `30G`까지 증가했음
  - 체크리스트 기록을 위해 failed DerivedData만 정리한 뒤 현재 남은 공간은 `30Gi`, 현재 `DerivedData` 사용량은 `2.1G`로 복구함
- iOS build-space recovery and blocker revalidation follow-up 이후:
  - 재생성 가능한 iOS/Xcode 빌드 산출물만 정리함: `build/ios/*`, `DerivedData/ModuleCache.noindex`, `flutter_tools.*`
  - 정리 후 `/`와 `/System/Volumes/Data` 여유 공간은 `46Gi`까지 회복됐고, `build/ios`는 `0B`, `DerivedData`는 `30M`으로 감소함
  - 같은 `flutter build ios --debug --simulator` rerun에서 `No space left on device`는 재현되지 않음
  - 새 first blocker는 Xcode compile 단계의 `Lexical or Preprocessor Issue: 'health/health-Swift.h' file not found`임
  - 직접 오류 위치는 `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/HealthPlugin.m:1:8`이고, plugin 소스는 `#import <health/health-Swift.h>`를 직접 사용함
  - 현재 build gate가 compile 단계에서 멈추므로 `flutter run` / `xcrun simctl launch` 기반 launch rerun은 아직 성립하지 않음
  - baseline fallback `FBLPromises.framework` dyld crash는 이번 턴에서 재검증되지 않았고, `last known fallback blocker`로만 유지됨
- 최신 모바일 QA 실행 스냅샷:
  - Android simulator Tier 1, Tier 2~3 재검수 완료
  - 기존 모바일 QA findings 6건은 Android 재검수 + final self-check 기준 해소 확인
  - Android `HealthPlugin` host activity follow-up은 runtime sanity 기준 해소 확인
  - iOS simulator는 `copy-free materialization` 이후 internal `pod install`과 `grpc` helper blocker를 통과함
  - build-space recovery 이후 `No space left on device`는 해소됨
  - `health` follow-up에서 `HealthPlugin.m` import fallback 수정으로 `health/health-Swift.h` compile blocker는 재현되지 않음
  - `FirebaseFirestoreInternal` linkage follow-up에서 stale `weak_framework` / `.framework` embed 기대를 제거한 뒤 `flutter build ios --debug --simulator`가 정상 완료됨
  - 같은 follow-up에서 `xcrun simctl launch` 후 `UIKitApplication:com.ymcompany.lifeapp`가 simulator에서 계속 살아 있어 launch gate도 복구됨
  - 현재 `Runner.debug.dylib`의 `otool -L`에는 `@rpath/FBLPromises.framework/FBLPromises`가 더 이상 나타나지 않음
- 잔여 경고:
  - CocoaPods / FlutterFire run script output warning
  - 이번 UI 리팩터링 자체의 컴파일 실패는 아님

## 10. 현재 잔여 백로그

이번 트랙의 구조 개편과 1차 모바일 QA, 그리고 iOS/Android platform follow-up은 모두 닫혔습니다.

1. 현재 열린 모바일 blocker 없음
   - iOS simulator build/launch blocker는 `FirebaseFirestoreInternal` linkage follow-up에서 해소됨
   - `flutter build ios --debug --simulator`와 `xcrun simctl launch`가 모두 통과해 iOS visual QA gate가 다시 열림
   - `FBLPromises.framework` dyld crash도 더 이상 재현되지 않아 blocker 목록에서 제거함

## 11. 판단

이 트랙은 단순한 색상 교체가 아니라 아래 3개를 묶은 작업으로 보는 것이 맞습니다.

- 시각 언어 통일
- 대형 화면 구조 분해
- 피드백/메시지/시트 문법 통합

즉 현재 상태는 `예쁜 화면 몇 개를 만든 것`이 아니라,
`앱 전체가 같은 제품처럼 보이도록 설계/구조/상호작용 규칙을 다시 세운 상태`입니다.

## 12. 최신 추가 반영 (2026-03-10 late update)

- `lib/` 기준 direct `Card(` 사용처 정리 완료
- 보조 위젯까지 공통 표면으로 수렴
  - onboarding persona cards
  - sleep analysis result/detail
  - timer coach / permission widgets
  - stats helper cards
  - session summary helper
- 후속 문서 추가
  - `2026-03-10_ui-productization-refactor_checklist.md`
  - `2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
- 실제 모바일 QA 실행 및 재검수 반영
  - Android Tier 1, Tier 2~3 재검수 완료
  - final self-check에서 `account_light_en` compact-width overflow 해소 확인
  - Android `HealthPlugin` host activity follow-up runtime sanity 통과
  - iOS simulator gate 재검수 결과 `FBLPromises.framework` blocker 지속 확인
  - dedicated iOS follow-up에서도 `pod install` 후 embed phase가 다시 사라지는 현상 확인
  - CocoaPods integration persistence follow-up에서도 baseline 복구 후 동일 blocker 재현 확인
  - runtime linkage follow-up에서 `use_frameworks!` 제거 후 CocoaPods link flags가 library 스타일로 변경되는 것 확인
  - 같은 follow-up에서 fresh build/run은 `gRPC-Core.modulemap` 누락으로 build 단계에서 차단되는 것 확인
  - gRPC modulemap follow-up에서 `post_install grpc shim`을 추가했지만 legacy path가 실제 생성되지 않아 같은 build blocker가 유지되는 것 확인
  - gRPC modulemap persistence follow-up에서 `post_integrate`까지 포함한 helper 전략으로 수동 `pod install` 기준 legacy path materialization은 성공했지만, `flutter build` 경로의 internal `pod install`에서는 `post_install` copy failure가 새 blocker로 드러난 것 확인
  - gRPC post-install copy failure follow-up에서 `post_install` 호출 제거 후에도 `post_integrate`의 동일 copy failure가 first blocker로 남는 것 확인
  - gRPC copy-free materialization follow-up에서 internal `pod install`과 `post_integrate` copy failure가 해소되고, 새 first blocker가 Xcode build 단계의 `No space left on device`로 이동한 것 확인
  - build-space recovery and blocker revalidation follow-up에서 `No space left on device`도 해소되고, 새 first blocker가 `health/health-Swift.h file not found`로 이동한 것 확인
  - health generated header export follow-up에서 `health-Swift.h` blocker는 해소됐고, 새 first blocker가 `Framework 'FirebaseFirestoreInternal' not found`로 이동한 것 확인
  - FirebaseFirestoreInternal linkage follow-up에서 stale framework linkage/embed 기대 제거 후 iOS simulator build와 launch가 모두 복구된 것 확인
