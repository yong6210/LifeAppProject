Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS Visual QA Rerun And Final Mobile Closure Checklist

## 진행 체크리스트

- [완료] 1. iOS Tier 1 visual QA rerun 및 결과 기록
- [완료] 2. iOS Tier 2~3 visual QA rerun 및 결과 기록
- [대기] 3. 필요 시 날짜형 findings 문서 갱신
- [대기] 4. 필요 시 좁은 iOS UI 수정
- [대기] 5. 수정 화면 iOS 재검수
- [대기] 6. findings/status/checklist/mobile QA 문서 동기화
- [대기] 7. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-visual-qa-rerun-and-final-mobile-closure_plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-visual-qa-rerun-and-final-mobile-closure_context.md`
  - `docs/review/2026-03-10_ui-productization-ios-visual-qa-rerun-and-final-mobile-closure_checklist.md`
- 실행 근거:
  - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - `QA_SCENARIO home_light_en -> timer_focus_light_en -> timer_sleep_light_en -> workout_light_en -> account_light_en -> home_dark_ko -> timer_focus_dark_ko -> timer_sleep_dark_ko -> workout_dark_ko -> account_dark_ko` 순차 로그 확인
  - `xcrun simctl io ... screenshot`로 Tier 1 rerun 캡처 수집
  - hot restart 직후 `home_light_en` probe도 별도 수행
- 판정 결과:
  - Timer / Sleep / Workout / Account는 iOS compact width에서 `Pass`
  - `Home dark/ko`는 `Pass`
  - `Home light/en`은 hot restart 직후 probe 세트가 반복해서 Timer focus/sleep 화면으로 떨어져 `Issue`
  - iOS launch blocker나 `FBLPromises` 계열 dyld crash는 이번 rerun에서 재현되지 않음
- 문서 반영:
  - `/Users/yumin/development/Flutter_Project/life_app/docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`에 `2026-03-10 iOS Tier 1 visual QA rerun 기록` 섹션 추가
- 범위 판단:
  - 이번 단계는 Tier 1 rerun과 결과 기록만 수행
  - findings 분리, 코드 수정, SSOT 동기화는 아직 하지 않음

## 2번 완료 반영

- 실행 근거:
  - bulk rerun:
    - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t /Users/yumin/development/Flutter_Project/life_app/tool/android_tier23_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
    - `QA_SCENARIO community_light_en -> journal_light_en -> stats_light_en -> cross_domain_light_en -> backup_light_en -> wearable_light_en -> paywall_light_en -> more_light_en -> schedule_light_en -> onboarding_light_en -> community_dark_ko -> journal_dark_ko -> stats_dark_ko -> cross_domain_dark_ko -> backup_dark_ko -> wearable_dark_ko -> paywall_dark_ko -> more_dark_ko -> schedule_dark_ko -> onboarding_dark_ko`
  - targeted probes:
    - `flutter run ... --dart-define=QA_SCENARIO_LABEL=community_light_en`
    - `flutter run ... --dart-define=QA_SCENARIO_LABEL=paywall_light_en`
    - `flutter run ... --dart-define=QA_SCENARIO_LABEL=cross_domain_light_en`
    - `flutter run ... --dart-define=QA_SCENARIO_LABEL=wearable_dark_ko`
  - rerun 중 `stats_light_en`에서 `lib/features/stats/stats_page_sections.dart:723` `Row` 기준 `RenderFlex overflowed` 로그가 재현됐고, `cross_domain_light_en` 단일 probe는 7초 후에도 skeleton state로 남았음
- QA 지원 수정:
  - `/Users/yumin/development/Flutter_Project/life_app/tool/android_tier23_visual_qa_app.dart`에 `QA_SCENARIO_LABEL` 필터를 추가
  - `dart analyze /Users/yumin/development/Flutter_Project/life_app/tool/android_tier23_visual_qa_app.dart` 결과 `No issues found!`
- 판정 결과:
  - `Pass`: Community, Journal, Backup, Wearable, Paywall, More, Schedule, Onboarding
  - `Issue`: Stats (`stats_light_en` compact-width overflow), Cross-domain analytics (`cross_domain_light_en` loading persistence)
- 문서 반영:
  - `/Users/yumin/development/Flutter_Project/life_app/docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`에 `2026-03-10 iOS Tier 2~3 visual QA rerun 기록` 섹션 추가
- 범위 판단:
  - 이번 단계는 Tier 2~3 rerun과 결과 기록만 수행
  - findings 분리, product 코드 수정, SSOT 동기화는 아직 하지 않음
