# UI Productization Mobile QA Execution Checklist (2026-03-10)

Status: Completed (Closed with follow-ups)
Owner: Engineering / Design
Last Updated: 2026-03-10
Related:
- `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-execution_plan.md`
- `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-execution_context.md`
- `docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
- `docs/review/2026-03-10_ui-productization-refactor_status.md`
- `docs/review/2026-03-10_ui-productization-refactor_checklist.md`

## 실행 원칙
- 한 번에 하나의 항목만 수행한다.
- 각 항목 완료 시 즉시 체크리스트 상태를 갱신한다.
- 수정은 실제로 확인된 이슈만 다룬다.

## 진행 체크리스트
- [완료] 1. 모바일 QA 실행 기준 고정 및 simulator/emulator 기동 확인
- [완료] 2. iOS simulator Tier 1 화면 QA 실행 및 기록
- [완료] 3. iOS simulator Tier 2~3 화면 QA 실행 및 기록
- [완료] 4. Android emulator Tier 1 화면 QA 실행 및 기록
- [완료] 5. Android emulator Tier 2~3 화면 QA 실행 및 기록
- [완료] 6. 날짜형 findings review 문서 분리 작성
- [완료] 7. findings 기준 좁은 UI 수정
- [완료] 8. 수정 화면 iOS/Android 재검수
- [완료] 9. 상태/체크리스트/디자인 리뷰 문서 동기화
- [완료] 10. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영
- 실행 flavor 고정:
  - 기본은 `prod`
  - 실행 차단 시에만 `staging`으로 낮추고 이유를 기록
- 로컬 기기 매트릭스 확정:
  - iOS: `iPhone 16`, `iPhone 16 Pro`, `iPhone 16e`
  - Android: `Pixel_9a`, `Medium_Phone_API_36.0`
- 대체 기준 확정:
  - `iPhone 16` -> `iPhone 15 class`
  - `iPhone 16 Pro` -> `iPhone 15 Pro class`
  - `iPhone 16e` -> `SE-class/compact surrogate`
  - `Pixel_9a` -> `Pixel 8 class`
  - `Medium_Phone_API_36.0` -> `compact width Android surrogate`
- 기동 확인:
  - `xcrun simctl list devices available`에서 `iPhone 16` boot 확인
  - `adb devices`에서 `emulator-5554 device` 확인
  - `flutter devices`에서 iOS/Android 실행 대상 인식 확인
- 참고:
  - `flutter devices`의 physical device browse 오류는 현재 simulator/emulator QA 게이트를 막지 않음

## 2번 완료 반영
- QA harness 검증:
  - `dart format tool/ios_tier1_visual_qa_app.dart`
  - `flutter analyze tool/ios_tier1_visual_qa_app.dart`
- 실행 근거:
  - `xcrun simctl boot F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7`
  - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - build/install 완료 후 수동 `xcrun simctl launch booted com.ymcompany.lifeapp`로 재현 확인
- 확인 결과:
  - iOS simulator에서 Tier 1 QA 실행은 실제로 시작됐지만, 앱이 첫 프레임 전 launch blocker로 종료됨
  - `launchd_sim` 로그: `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`
  - 종료 컨텍스트: `Runner.debug.dylib` 참조 후 `dyld(6) code:1`
- 범위 판단:
  - 이번 단계에서는 코드 수정 없이 실행 결과와 차단 사유만 문서화
  - Tier 1 개별 화면 시각 판정은 iOS launch blocker 해소 후 재시도 필요

## 3번 완료 반영
- 실행 근거:
  - `xcrun simctl launch booted com.ymcompany.lifeapp`
  - launch 직후 simulator screenshot으로 SpringBoard 복귀 확인
  - `xcrun simctl spawn booted log show --last 2m ...`로 종료 로그 재확인
- 확인 결과:
  - Tier 2~3 역시 첫 프레임 전 launch blocker로 종료되어 개별 화면 시각 판정 불가
  - `launchd_sim` 로그: `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`
  - 종료 컨텍스트: `Runner.debug.dylib` 참조 후 `dyld(6) code:1`
- 범위 판단:
  - Tier 2~3는 별도 화면 진입 문제가 아니라 app-level iOS launch blocker에 의해 일괄 차단됨
  - 이번 단계에서도 코드 수정 없이 실행 결과와 차단 사유만 기록

## 4번 완료 반영
- 실행 근거:
  - `adb devices -l`
  - `flutter devices --device-timeout 20`
  - `flutter run -d emulator-5554 -t tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - `adb shell monkey -p com.ymcompany.lifeapp -c android.intent.category.LAUNCHER 1`
  - timed screencap으로 `home/timer/sleep/workout/account`의 `light-en`, `dark-ko` 시나리오 캡처
- 확인 결과:
  - Android Tier 1 launch 자체는 성공했고 `QA_SCENARIO` 로그가 10개 시나리오 전부 순차 실행됨
  - `home_light_en`, `timer_focus_light_en`은 visual gate 통과
  - `timer_sleep_light_en`부터 `Do Not Disturb` permission dialog가 떠서 workout/account/home_dark/timer_dark/workout_dark/account_dark까지 지속 노출됨
  - logcat에서 `GeneratedPluginRegistrant`가 `HealthPlugin` 등록 중 `MainActivity cannot be cast to androidx.activity.ComponentActivity`를 보고함
  - Android logcat에서는 Flutter layout overflow 계열 예외는 재현되지 않음
- 범위 판단:
  - 이번 단계에서는 issue 기록만 수행하고 코드 수정은 하지 않음
  - Android Tier 1 findings는 이후 날짜형 findings 문서에서 좁게 분리

## 5번 완료 반영
- QA harness 검증:
  - `dart format tool/android_tier23_visual_qa_app.dart`
  - `flutter analyze tool/android_tier23_visual_qa_app.dart`
- 실행 근거:
  - `flutter run -d emulator-5554 -t tool/android_tier23_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - attached run stdout에서 Tier 2~3 layout/runtime 예외 수집
  - `adb shell monkey -p com.ymcompany.lifeapp -c android.intent.category.LAUNCHER 1`
  - timed screencap 세트 `/tmp/android_tier23_*.png` 확보
  - `adb logcat`에서 `QA_SCENARIO` 20개가 순차 실행된 것 확인
- 확인 결과:
  - `Community`는 Android compact width에서 `BoxConstraints forces an infinite width`가 발생했고, offending widget은 `lib/features/community/widgets/community_engagement_card.dart:124:25`의 `FilledButton`
  - `Journal`은 `journal_light_en`에서 `RenderFlex` right overflow `38px`, bottom overflow `16px`가 stdout으로 재현됐고, `journal_dark_ko` 캡처에서도 bottom overflow marker가 직접 보임
  - `Backup` light mode는 CTA row 주변 compact-width overflow가 재현됨
  - `Cross-domain`, `Wearable`, `Paywall`, `Schedule`, `Onboarding` light mode는 header/title contrast가 약해 첫 화면 가독성이 떨어짐
  - `Stats`, `More`, dark mode의 `Stats/Cross-domain/Backup/Wearable/Paywall/More/Schedule/Onboarding`은 시각적으로 안정적이었음
  - timed screenshot 세트는 `community_light_en` 이후 파일명 순서가 한 단계 밀리고 마지막 `onboarding_dark_ko`가 중복 저장돼, 판독 시 파일명 대신 screenshot 내부 `QA_SCENARIO` overlay를 기준으로 사용
  - Android runtime에서는 Tier 1과 동일하게 `GeneratedPluginRegistrant`가 `HealthPlugin` 등록 중 `MainActivity cannot be cast to androidx.activity.ComponentActivity`를 다시 보고했지만, visual scenario 20개는 모두 실행됨
- 범위 판단:
  - 이번 단계에서는 실행 결과와 시각 이슈만 문서화했고 제품 코드 수정은 하지 않음
  - 다음 단계에서 Tier 1, Tier 2~3 Android findings와 iOS launch blocker를 날짜형 findings 문서로 분리

## 6번 완료 반영
- 생성 문서:
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
- 분리 기준:
  - 실제 simulator/emulator에서 재현된 이슈만 포함
  - item 7에서 바로 손댈 `즉시 수정 대상`과 범위 외 `별도 추적`을 분리
- 즉시 수정 대상으로 고정한 항목:
  - Android Timer DND dialog persistence
  - Android Community compact-width infinite-width failure
  - Android Journal compact-width overflow
  - Android Backup light-mode CTA overflow
  - Light-theme header/title contrast regression bundle
- 별도 추적으로 분리한 항목:
  - iOS simulator launch blocker (`FBLPromises.framework`)
  - Android HealthPlugin runtime compatibility issue
- 범위 판단:
  - 이번 단계에서는 findings 문서 분리와 수정 범위 확정만 수행
  - 제품 코드 수정은 다음 7번 단계에서만 진행

## 7번 완료 반영
- 수정 대상:
  - `lib/features/timer/timer_page.dart`
  - `lib/features/community/widgets/community_engagement_card.dart`
  - `lib/features/journal/journal_page.dart`
  - `lib/features/journal/journal_page_sections.dart`
  - `lib/features/backup/backup_page.dart`
  - `lib/design/app_theme.dart`
  - `lib/widgets/product_primitives.dart`
  - `lib/features/stats/cross_domain_dashboard_sections.dart`
  - `lib/features/schedule/schedule_page.dart`
  - `lib/features/onboarding/onboarding_page.dart`
- 적용 내용:
  - Timer DND dialog를 route object로 추적하고 page dispose 시 제거되도록 조정해 cross-screen modal persistence를 막음
  - Community engagement CTA row를 compact width에서 vertical stack 또는 2-column flex로 전환해 infinite-width failure를 피함
  - Journal은 상단 title row에 `Expanded`를 적용하고, compact width에서 calendar cell density/padding/aspect ratio를 낮춰 overflow를 줄임
  - Backup action cards를 small width에서 vertical stack으로 전환하고 label을 2줄/ellipsis 처리해 light-mode CTA overflow를 줄임
  - App bar / section header / light-theme metadata 대비를 보정해 Cross-domain, Wearable, Paywall, Schedule, Onboarding 계열의 title/header readability를 높임
- 정적 검증:
  - `dart format` 대상 수정 파일 전부 실행
  - `flutter analyze` 대상 수정 파일 10개 기준 `No issues found!`
- 범위 판단:
  - findings 문서의 즉시 수정 대상 5개만 반영
  - iOS launch blocker와 Android HealthPlugin runtime compatibility issue는 이번 단계에서 수정하지 않음
  - visual re-QA는 다음 8번 단계에서 별도로 수행

## 8번 완료 반영
- 재검수 중 추가 보정:
  - `lib/features/timer/timer_page.dart`, `lib/services/accessibility/timer_announcer.dart`
  - Timer listener/init microtask에서 deactivated-context 접근이 드러나 `BuildContext` 의존을 제거하고 cached localization/text-direction, mounted guard, tracked dialog route 정리를 적용
  - `tool/android_tier23_visual_qa_app.dart`에 `QA_SCENARIO_SET`, `QA_SCENARIO_DELAY_MS`를 추가해 focused light recheck를 지원
- 정적 검증:
  - `dart format lib/features/timer/timer_page.dart lib/services/accessibility/timer_announcer.dart tool/android_tier23_visual_qa_app.dart`
  - `flutter analyze lib/features/timer/timer_page.dart lib/services/accessibility/timer_announcer.dart tool/android_tier23_visual_qa_app.dart`
  - 결과: `No issues found!`
- 재검수 실행 근거:
  - `flutter run -d emulator-5554 -t tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - `flutter run -d emulator-5554 -t tool/android_tier23_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - `flutter run -d emulator-5554 -t tool/android_tier23_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod --dart-define=QA_SCENARIO_SET=light_recheck --dart-define=QA_SCENARIO_DELAY_MS=8000`
  - `xcrun simctl launch booted com.ymcompany.lifeapp`
- 확인 결과:
  - Android Tier 1에서 기존 DND dialog persistence는 재현되지 않았고, dialog는 Timer 시나리오 안에서만 표시됨
  - Android Tier 1 재검수 중 신규 `account_light_en` compact-width overflow가 드러났고, stdout 기준 `A RenderFlex overflowed by 63 pixels on the right.` / `lib/features/account/account_page.dart:141:22`로 기록
  - Android Tier 2~3 full rerun과 focused light rerun에서 기존 `Community` infinite-width, `Journal` overflow, `Backup` overflow는 재현되지 않았음
  - `Cross-domain`, `Wearable`, `Paywall`, `Schedule`, `Onboarding` light mode의 contrast regression은 exact capture 기준 해소됨
  - iOS는 post-fix gate 재검수에서도 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`로 약 68ms~82ms 내 종료돼 visual recheck가 계속 차단됨
  - Android `HealthPlugin`의 `MainActivity cannot be cast to androidx.activity.ComponentActivity` runtime note는 재검수에서도 계속 남음
- 범위 판단:
  - item 8은 수정 화면 재검수와 residual/new issue 문서화까지 수행하고 종료
  - 다음 단계에서는 문서 SSOT를 갱신하면서 `account_light_en` 신규 이슈와 iOS blocker 지속 상태를 반영해야 함

## 9번 완료 반영
- 동기화 대상:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
- 반영 내용:
  - 상태 문서의 최신 검증 스냅샷을 Android 재검수, iOS gate 재확인, 신규 `account_light_en` 이슈 기준으로 갱신
  - 원본 refactor 체크리스트 10번을 `실제 모바일 시각 QA 실행 및 결과 동기화` 완료 상태로 전환
  - findings 문서를 `Partially Resolved`로 바꾸고, 기존 F1~F5는 해소/재검수 완료, `F6 account_light_en`은 신규 open issue로 승격
- 디자인 리뷰 판단:
  - `docs/design_review.md`는 검토했지만 새 공통 시각 규칙이 추가되지 않아 수정하지 않음
  - 이번 단계의 변화는 shared design language 변경이 아니라 QA 결과 동기화와 residual issue 정리로 판단

## 10번 완료 반영
- self-check 기준:
  - 누락 요구사항, 예외 처리 위험, 보안상 취약점, 맥락 노트 준수 여부를 최종 대조
  - Android 최종 잔여 UI defect였던 `account_light_en` compact-width overflow의 근거 위치를 재검토
- 추가 수정:
  - `lib/features/account/account_page.dart`
  - header row에 `Expanded`, `maxLines: 2`, `TextOverflow.ellipsis`를 적용해 compact width에서 title row가 유연하게 수용되도록 조정
- 검증:
  - `dart format lib/features/account/account_page.dart`
  - `flutter analyze lib/features/account/account_page.dart`
  - `flutter run -d emulator-5554 -t tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - 최종 rerun stdout에서 `QA_SCENARIO account_light_en` 진입 확인, `RenderFlex overflowed` 미재현
- 최종 판단:
  - Android UI productization QA에서 열려 있던 시각 이슈는 모두 닫힘
  - 잔여 open issue는 `iOS FBLPromises.framework` launch blocker와 Android `HealthPlugin` host activity compatibility 2건뿐임
  - 두 항목은 visual polish 범위를 넘는 platform/runtime 후속 이슈로 유지
