# UI Productization Refactor Mobile Visual QA

- Status: In Progress
- Owner: Design / Engineering
- Last Updated: 2026-03-10
- Related:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/design_review.md`

## 1. 목적

구조 리팩터링과 공통 UI 문법 정리가 끝난 뒤, 실제 모바일 밀도/여백/가독성을
검수하기 위한 실행 문서입니다.

이 문서는 "무엇을 볼 것인가"를 고정하는 용도이며,
현재 시점에는 QA 템플릿 작성까지 완료된 상태입니다.

## 2. 기본 확인 기준

- 브랜드 색상은 아래 2개만 강조에 사용되는지 확인
  - Main: `#3D5A80`
  - Secondary: `#98C1D9`
- 배경은 neutral 중심인지 확인
- hero를 제외한 화면 전체 그라데이션 남용이 없는지 확인
- CTA 우선순위가 한 화면 안에서 명확한지 확인
- empty/error/info 상태가 공통 피드백 카드 문법으로 보이는지 확인
- bottom sheet / dialog가 plain Material 기본 스타일로 튀지 않는지 확인

## 3. 디바이스 매트릭스

### iOS

- iPhone 15 / iPhone 15 Pro
- iPhone SE class width

로컬 실행 기준(2026-03-10):
- `iPhone 16`을 `iPhone 15 class` 대체 기기로 사용
- `iPhone 16 Pro`를 `iPhone 15 Pro class` 대체 기기로 사용
- `iPhone 16e`를 `SE-class/compact surrogate`로 사용

### Android

- Pixel 8 class
- compact width Android device

로컬 실행 기준(2026-03-10):
- `Pixel_9a`를 `Pixel 8 class` 대체 기기로 사용
- `Medium_Phone_API_36.0`를 `compact width Android surrogate`로 사용

### 확인 모드

- 시스템 라이트 모드
- 시스템 다크 모드
- 한국어 / 영어

## 4. 우선 검수 화면

### Tier 1

- Home
- Timer
- Sleep
- Workout
- Account

### Tier 2

- Community
- Journal
- Stats
- Cross-domain analytics
- Backup

### Tier 3

- Wearable
- Paywall
- More
- Schedule
- Onboarding

## 5. 화면별 체크 항목

### Home

- 헤더와 첫 hero 카드가 첫 화면에서 과밀하지 않은가
- 루틴 카드 CTA가 겹치거나 잘리지 않는가
- 데일리 진행 카드의 숫자/배지/CTA가 자연스럽게 읽히는가

### Timer

- 빠른 카드 3종이 작은 폭에서도 눌리기 쉬운가
- 설정 시트, init dialog, DND dialog가 화면 밖으로 넘치지 않는가
- 하단 컨트롤과 상태 카드가 계층적으로 보이는가

### Sleep

- legacy sleep / detail page의 정보 밀도가 과하지 않은가
- 수면 분석 카드와 상세 화면에서 색상 규칙 위반이 없는가

### Workout

- navigator 카드와 legacy workout 화면의 강조 강도가 일관적인가
- 선택 상태와 CTA가 한눈에 구분되는가

### Account / Backup

- 계정 상태, 프리미엄, 백업, 삭제 위험 액션의 위계가 명확한가
- 정보 시트/삭제 다이얼로그가 제품형 문법으로 보이는가

### Community

- 챌린지 카드와 보상 카드가 같은 제품 언어로 보이는가
- create/join/store 시트의 여백과 액션 배치가 안정적인가

### Journal / Stats / Cross-domain

- 빈 상태와 에러 상태가 plain text처럼 보이지 않는가
- 표/차트/요약 카드의 여백과 타이포가 과밀하지 않은가

## 6. 기록 포맷

각 화면은 아래 형식으로 기록합니다.

- Screen:
- Device:
- Theme:
- Locale:
- Result: Pass / Issue
- Notes:
- Follow-up:

## 7. 실행 전제

- 코드 기준 최신 검증 상태
  - `flutter analyze` 통과
  - `flutter build macos --debug --flavor prod --dart-define=FLAVOR=prod` 통과
- iOS Tier 1 launch gate는 `iPhone 16` simulator에서 실행함
- Android Tier 1, Tier 2~3 compact-width 실행은 `Pixel_9a`에서 완료
- iOS는 simulator launch blocker로 개별 화면 검수가 계속 차단됨

## 8. 2026-03-10 iOS Tier 1 실행 기록

- Screen: App Launch Gate (Tier 1: Home / Timer / Sleep / Workout / Account)
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: N/A - first frame not reached
- Locale: N/A - first frame not reached
- Result: Issue
- Notes:
  - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`로 실행
  - iOS simulator 빌드와 설치는 완료됐지만, 첫 Tier 1 프레임 렌더 전에 앱이 즉시 종료됨
  - `launchd_sim` 로그에서 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`가 보고됐고, `Runner.debug.dylib` 참조 후 `dyld(6) code:1`로 약 76ms 내 종료됨
  - 수동 `xcrun simctl launch booted com.ymcompany.lifeapp`도 동일하게 재현됐고, simulator는 SpringBoard에 머뭄
- Follow-up:
  - iOS simulator launch blocker로 취급
  - `FBLPromises.framework` embedding/linking 문제 해결 후 Tier 1 개별 화면 시각 QA 재시도 필요

## 9. 2026-03-10 iOS Tier 2~3 실행 기록

- Screen: App Launch Gate (Tier 2: Community / Journal / Stats / Cross-domain analytics / Backup, Tier 3: Wearable / Paywall / More / Schedule / Onboarding)
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: N/A - first frame not reached
- Locale: N/A - first frame not reached
- Result: Issue
- Notes:
  - Tier 1 실행 후 설치된 동일 iOS build에 대해 `xcrun simctl launch booted com.ymcompany.lifeapp`로 launch gate 재검증
  - 앱 아이콘 탭 후 즉시 SpringBoard로 복귀했고, Tier 2~3 화면 진입 전 종료가 재현됨
  - `launchd_sim` 로그에서 동일하게 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`가 보고됐고, `Runner.debug.dylib` 참조 후 `dyld(6) code:1`로 약 73ms 내 종료됨
- Follow-up:
  - Tier 2~3도 개별 화면 문제 이전에 iOS simulator launch blocker에 의해 차단됨
  - `FBLPromises.framework` embedding/linking 문제 해결 후 Tier 2~3 시각 QA를 처음부터 다시 수행해야 함

## 10. 2026-03-10 Android Tier 1 실행 기록

- Screen: Home
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Pass
- Notes:
  - `adb devices -l`, `flutter devices --device-timeout 20`로 `emulator-5554` 확인 후 실행
  - `flutter run -d emulator-5554 -t tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`로 build/install 완료
  - launch 후 별도 보정 캡처에서 home hero, summary card, CTA 계층은 Android compact width에서 정상 표시
- Follow-up:
  - 없음

- Screen: Timer
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Pass
- Notes:
  - `timer_focus_light_en` 시나리오에서 quick cards, main CTA, control row가 overflow 없이 표시됨
  - Android logcat에서 `BoxConstraints`, `RenderFlex overflow`, `Trailing widget consumes` 계열 Flutter layout 예외는 재현되지 않음
- Follow-up:
  - 없음

- Screen: Sleep
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - `timer_sleep_light_en` 시나리오에서 `Let Life App override Do Not Disturb...` permission dialog가 화면 중앙을 가리며 첫 화면을 막음
  - 이후 같은 dialog가 다른 Tier 1 화면으로 넘어가도 유지돼 시각 QA를 오염시킴
- Follow-up:
  - Timer permission dialog lifecycle을 Tier 1 findings에 포함해야 함

- Screen: Workout
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - `workout_light_en` 시나리오에서 Timer에서 뜬 DND permission dialog가 그대로 남아 workout card hierarchy를 가림
  - underlying layout 자체의 overflow는 보이지 않았지만 modal persistence 때문에 정상 판정 불가
- Follow-up:
  - cross-screen modal persistence 원인 분리 필요

- Screen: Account
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - `account_light_en` 시나리오에서도 동일 DND permission dialog가 유지돼 account/subscription hierarchy 확인을 방해함
  - sign-in card와 language/theme controls는 배경에서 보이지만 modal이 핵심 검수를 막음
- Follow-up:
  - cross-screen modal persistence 원인 분리 필요

- Screen: Home
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Issue
- Notes:
  - `home_dark_ko` 시나리오에서도 동일 DND permission dialog가 남아 dark mode home 검수를 막음
- Follow-up:
  - dialog persistence 해결 후 재검수 필요

- Screen: Timer
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Issue
- Notes:
  - `timer_focus_dark_ko`, `timer_sleep_dark_ko` 시나리오 모두 DND permission dialog가 우선 노출돼 실제 timer content 검수를 막음
- Follow-up:
  - dialog presentation 조건 및 dismiss 흐름 확인 필요

- Screen: Workout
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Issue
- Notes:
  - `workout_dark_ko` 시나리오에서 timer-origin dialog가 그대로 남아 workout 정보를 가림
- Follow-up:
  - dialog persistence 해결 후 재검수 필요

- Screen: Account
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Issue
- Notes:
  - `account_dark_ko` 시나리오에서 same modal persistence 재현
- Follow-up:
  - dialog persistence 해결 후 재검수 필요

- Screen: Android launch/runtime note
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: N/A
- Locale: N/A
- Result: Issue
- Notes:
  - logcat에서 `GeneratedPluginRegistrant`가 `cachet.plugins.health.HealthPlugin` 등록 중 `MainActivity cannot be cast to androidx.activity.ComponentActivity`를 보고했지만 앱은 계속 실행됨
  - visual launch 자체는 성공했으나 Android activity/plugin compatibility issue로 분류 필요
- Follow-up:
  - findings 문서에서 Android runtime issue로 별도 분리 필요

## 11. 2026-03-10 Android Tier 2~3 실행 기록

- 실행 메모:
  - `flutter run -d emulator-5554 -t tool/android_tier23_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`로 attached run 실행
  - layout/runtime 예외는 attached `flutter run` stdout을 기준으로 기록
  - 후속 수동 캡처는 `/tmp/android_tier23_*.png` 세트로 확보했고, 파일명 순서는 `community_light_en` 이후 1개씩 밀리며 마지막 `onboarding_dark_ko`가 중복 저장됨
  - 따라서 수동 캡처 판독 시에는 파일명보다 각 screenshot 우상단의 `QA_SCENARIO` overlay를 기준으로 화면을 식별

- Screen: Community
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - `community_light_en`에서 `BoxConstraints forces an infinite width`가 발생했고, offending widget은 `FilledButton` in `lib/features/community/widgets/community_engagement_card.dart:124:25`
  - 이후 render fallout과 null-check 기반 paint 예외가 연쇄적으로 발생했고, 수동 캡처에서도 header/body가 비고 CTA만 남은 compact-width broken state가 확인됨
- Follow-up:
  - Community engagement card/button width 제약 수정 후 Android compact width 재검수 필요

- Screen: Journal
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - attached run stdout에서 `journal_light_en` 진입 시 `A RenderFlex overflowed by 38 pixels on the right.` 및 `A RenderFlex overflowed by 16 pixels on the bottom.`이 기록됨
  - 후속 timed screenshot 세트는 시나리오 순서가 밀려 `journal_light_en`의 안정적인 정지 프레임을 보존하지 못했지만, compact-width overflow 자체는 stdout으로 재현 근거가 확보됨
- Follow-up:
  - Journal calendar/detail card compact-width layout 조정 후 light mode 재검수 필요

- Screen: Stats
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Pass
- Notes:
  - `stats_light_en` 캡처에서 tab bar, card stack, safe-area spacing은 compact width에서 안정적이었고 overflow 예외도 동반되지 않음
  - 수동 캡처 시점이 placeholder card 상태였지만 layout breakage는 관찰되지 않음
- Follow-up:
  - 없음

- Screen: Cross-domain analytics
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - `cross_domain_light_en` 캡처에서 page title과 top metadata가 light surface 위에서 지나치게 옅게 렌더되어 첫 화면 가독성이 떨어짐
  - metric stack 자체는 세로 흐름을 유지했지만 light theme text contrast가 제품형 기준에 못 미침
- Follow-up:
  - light theme header/meta contrast 조정 후 재검수 필요

- Screen: Backup
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - attached run stdout에서 `backup_light_en` 구간에 right overflow가 보고됐고, 수동 캡처에서도 `One-tap backup`, `Restore backup` CTA 주변에 compact-width overflow marker가 노출됨
  - header와 option list는 보이지만 핵심 CTA row가 light compact width에서 안정적이지 않음
- Follow-up:
  - backup CTA row의 width allocation과 label fit 조정 필요

- Screen: Wearable
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - `wearable_light_en` 캡처에서 page title이 light background에 거의 녹아 첫 인지가 약함
  - 연결 카드와 metric cards의 구조는 안정적이지만 heading contrast가 제품형 가독성 기준에 미달
- Follow-up:
  - light theme heading contrast 조정 후 재검수 필요

- Screen: Paywall
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - `paywall_light_en` 캡처에서 page title이 background와 충분히 분리되지 않아 header readability가 낮음
  - subscription error card 자체는 stable하지만 light theme typography 대비가 약함
- Follow-up:
  - light theme paywall header contrast 보정 필요

- Screen: More
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Pass
- Notes:
  - `more_light_en` 캡처에서 section header와 category cards가 compact width에서 잘리고 겹치지 않았음
  - primary navigation card hierarchy도 안정적이었음
- Follow-up:
  - 없음

- Screen: Schedule
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - `schedule_light_en` 캡처에서 page title과 date line이 light background에 비해 너무 옅어 상단 정보 인지가 약함
  - schedule cards와 FAB layout은 안정적이지만 header contrast issue가 남음
- Follow-up:
  - light theme header/date contrast 조정 후 재검수 필요

- Screen: Onboarding
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - `onboarding_light_en` 캡처에서 `Get Started`와 hero headline이 거의 배경에 녹아 onboarding 첫 화면 가독성이 떨어짐
  - icon, body copy, CTA row는 화면 안에 유지되지만 visual emphasis가 과도하게 약함
- Follow-up:
  - light theme onboarding hero/title contrast 조정 후 재검수 필요

- Screen: Community
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Issue
- Notes:
  - `community_dark_ko`에서도 light mode와 동일하게 engagement section이 비고 CTA만 남는 broken state가 재현됨
  - attached run stdout에서 community infinite-width failure가 dark scenario에서도 반복됨
- Follow-up:
  - Community compact-width layout issue는 theme-independent defect로 findings에 승격 필요

- Screen: Journal
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Issue
- Notes:
  - `journal_dark_ko` 캡처에서 calendar row 상단에 `BOTTOM OVERFLOWED BY 16 PIXELS` marker가 직접 노출됨
  - detail card는 보이지만 compact width에서 journal calendar block이 dark mode에서도 안정적이지 않음
- Follow-up:
  - Journal calendar vertical density와 chip/day cell fit 조정 필요

- Screen: Stats
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Pass
- Notes:
  - `stats_dark_ko` 캡처에서 summary hero, donut card, metric pills가 overflow 없이 안정적으로 표시됨
  - dark theme 대비와 card hierarchy도 양호함
- Follow-up:
  - 없음

- Screen: Cross-domain analytics
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Pass
- Notes:
  - `cross_domain_dark_ko` 캡처에서 range selector, metric stack, correlation cards가 compact width에서 잘리지 않고 유지됨
  - dark theme에서 header contrast도 충분함
- Follow-up:
  - 없음

- Screen: Backup
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Pass
- Notes:
  - `backup_dark_ko` 캡처에서 CTA row, option list, header가 overflow 없이 안정적으로 렌더됨
  - light mode에서 보였던 CTA clipping marker는 dark mode 정지 캡처에서 재현되지 않음
- Follow-up:
  - 없음

- Screen: Wearable
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Pass
- Notes:
  - `wearable_dark_ko` 캡처에서 connection card와 health metric cards가 compact width에서 균형 있게 유지됨
  - title/CTA contrast도 충분함
- Follow-up:
  - 없음

- Screen: Paywall
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Pass
- Notes:
  - `paywall_dark_ko` 캡처는 구독 정보 error state였지만 message card와 surrounding layout은 안정적이었음
  - compact width clipping이나 overflow marker는 보이지 않음
- Follow-up:
  - 없음

- Screen: More
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Pass
- Notes:
  - `more_dark_ko` 캡처에서 섹션 구조와 메뉴 카드 흐름이 compact width에 맞게 유지됨
  - dark theme typography contrast도 안정적이었음
- Follow-up:
  - 없음

- Screen: Schedule
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Pass
- Notes:
  - `schedule_dark_ko` 캡처에서 일정 카드, 날짜, FAB가 안전 영역 안에서 안정적으로 표시됨
  - compact-width clipping이나 low-contrast issue는 보이지 않음
- Follow-up:
  - 없음

- Screen: Onboarding
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Pass
- Notes:
  - `onboarding_dark_ko` 캡처에서 hero icon, headline, body, CTA가 한 화면에 안정적으로 배치됨
  - 수동 캡처 세트 마지막 두 장이 같은 frame으로 저장됐지만 onboarding dark visual verdict 자체는 일관되게 양호했음
- Follow-up:
  - 없음

- Screen: Android runtime note (Tier 2~3 harness)
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: N/A
- Locale: N/A
- Result: Issue
- Notes:
  - `GeneratedPluginRegistrant`가 다시 `cachet.plugins.health.HealthPlugin` 등록 중 `MainActivity cannot be cast to androidx.activity.ComponentActivity`를 보고함
  - `adb logcat` 기준 `QA_SCENARIO` 20개는 모두 순차 실행되어 visual QA 자체는 계속 진행됐음
- Follow-up:
  - Tier 1과 합쳐 Android runtime/plugin compatibility issue로 findings 문서에 별도 분리 필요

## 12. 2026-03-10 Android Tier 1 재검수 기록

- 실행 메모:
  - `flutter run -d emulator-5554 -t tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`로 Tier 1 harness 재실행
  - 최초 재검수 중 `TimerPage` listener/init microtask에서 deactivated-context 접근이 드러나 `timer_page.dart`, `timer_announcer.dart`를 좁게 보정한 뒤 동일 명령으로 재실행
  - 최종 attached run stdout에서 `QA_SCENARIO` 10개가 다시 순차 실행됐고, 확인 캡처는 `/tmp/android_tier1_recheck_*.png` 세트로 확보

- Screen: Timer / Sleep permission lifecycle
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - 재실행 기준 `timer_sleep_light_en`, `timer_focus_dark_ko`, `timer_sleep_dark_ko`에서 DND permission dialog는 Timer 시나리오 안에서만 표시됨
  - 후속 `workout_light_en`, `home_dark_ko`, `workout_dark_ko` 캡처에서는 이전처럼 modal이 잔류하지 않았음
  - 기존 Tier 1 blocker였던 cross-screen dialog persistence는 재현되지 않음
- Follow-up:
  - 없음

- Screen: Home / Workout
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - Timer 이후 화면 전환에서도 dialog 잔류 없이 hero/card hierarchy가 다시 정상 노출됨
  - 재검수 stdout에서 layout overflow 계열 예외는 함께 재현되지 않았음
- Follow-up:
  - 없음

- Screen: Account
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Issue
- Notes:
  - `account_light_en` 재검수에서 `A RenderFlex overflowed by 63 pixels on the right.`가 새로 보고됨
  - offending location은 `lib/features/account/account_page.dart:141:22`
  - Timer dialog persistence는 사라졌지만, light compact width의 account row fit 문제로 새 UI defect가 드러남
- Follow-up:
  - 다음 문서 동기화 단계에서 신규 open issue로 반영 필요

- Screen: Account
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Dark
- Locale: Korean
- Result: Pass
- Notes:
  - `account_dark_ko` 재검수 캡처에서는 overflow marker 없이 계정 카드와 설정 row가 안정적으로 유지됨
  - timed capture 세트 후반이 같은 dark frame으로 중복 저장됐지만 visual verdict는 일관되게 양호했음
- Follow-up:
  - 없음

- Screen: Android runtime note (post-fix Tier 1 recheck)
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: N/A
- Locale: N/A
- Result: Issue
- Notes:
  - 재검수에서도 `GeneratedPluginRegistrant`가 `cachet.plugins.health.HealthPlugin` 등록 중 `MainActivity cannot be cast to androidx.activity.ComponentActivity`를 다시 보고함
  - 다만 Tier 1 visual scenario 10개는 계속 진행돼 재검수 자체를 막지는 않았음
- Follow-up:
  - 별도 Android runtime/plugin compatibility issue로 유지

## 13. 2026-03-10 Android Tier 2~3 재검수 기록

- 실행 메모:
  - 전체 재검수: `flutter run -d emulator-5554 -t tool/android_tier23_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
  - light mode 집중 재검수: `flutter run -d emulator-5554 -t tool/android_tier23_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod --dart-define=QA_SCENARIO_SET=light_recheck --dart-define=QA_SCENARIO_DELAY_MS=8000`
  - full rerun과 focused rerun stdout 모두에서 기존 `Community` infinite-width, `Journal` overflow, `Backup` CTA overflow는 다시 보고되지 않음
  - light 집중 캡처는 `/tmp/recheck_*.png` 세트로 확보

- Screen: Community
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - full rerun stdout에서 기존 `BoxConstraints forces an infinite width`와 연쇄 paint failure가 재현되지 않았음
  - `community_dark_ko` 재검수 캡처에서는 이전 broken CTA-only state 없이 content body가 정상 렌더됨
  - focused light rerun의 named capture 저장 순서가 다시 어긋나 `community_light_en` 정지 프레임은 깨끗하게 보존되지 않았지만, light rerun stdout 기준 community-specific layout error는 남지 않았음
- Follow-up:
  - 없음

- Screen: Journal
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `journal_light_en` exact capture에서 header, calendar, detail card가 compact width 안에 들어왔고 overflow marker가 보이지 않음
  - `journal_dark_ko` 재검수 캡처에서도 이전 `BOTTOM OVERFLOWED BY 16 PIXELS` marker가 사라짐
  - rerun stdout에서도 `RenderFlex overflow`가 다시 보고되지 않았음
- Follow-up:
  - 없음

- Screen: Cross-domain analytics
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Pass
- Notes:
  - `cross_domain_light_en` exact capture에서 page title, range label, `Last updated` metadata가 이전보다 분리돼 읽힘
  - light mode 첫 화면의 contrast regression은 재현되지 않았고, vertical card stack도 안정적이었음
- Follow-up:
  - 없음

- Screen: Backup
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `backup_light_en` exact capture에서 `One-tap backup`, `Restore backup` CTA가 compact width에서 overflow marker 없이 stack됨
  - `backup_dark_ko`도 재검수에서 안정적으로 유지됐고, rerun stdout에 backup overflow가 다시 남지 않았음
- Follow-up:
  - 없음

- Screen: Wearable
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Pass
- Notes:
  - `wearable_light_en` exact capture에서 page title, connection card title, secondary metadata가 light surface 위에서 읽을 수 있는 대비로 회복됨
  - card density와 CTA 배치도 compact width에서 안정적이었음
- Follow-up:
  - 없음

- Screen: Paywall
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Pass
- Notes:
  - `paywall_light_en` exact capture에서 `Premium` title과 error-state card typography가 light background에서 충분히 분리됨
  - 이전 header readability issue는 재현되지 않았음
- Follow-up:
  - 없음

- Screen: Schedule
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Pass
- Notes:
  - `schedule_light_en` exact capture에서 title/date line 대비가 회복됐고, schedule cards와 FAB는 compact width에서 그대로 안정적이었음
  - light theme header/date contrast issue는 재현되지 않았음
- Follow-up:
  - 없음

- Screen: Onboarding
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Pass
- Notes:
  - `onboarding_light_en` exact capture에서 `Get Started`, hero headline, body copy가 light background와 명확히 분리됨
  - CTA row와 pagination도 한 화면 안에서 안정적으로 유지됨
- Follow-up:
  - 없음

- Screen: Android runtime note (post-fix Tier 2~3 recheck)
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: N/A
- Locale: N/A
- Result: Issue
- Notes:
  - full rerun과 focused rerun 모두에서 `GeneratedPluginRegistrant`의 `HealthPlugin` cast mismatch 로그는 계속 남음
  - UI overflow/contrast regressions는 줄었지만 Android host activity/plugin compatibility debt는 그대로 유지됨
- Follow-up:
  - 별도 Android runtime/plugin compatibility issue로 유지

## 14. 2026-03-10 iOS post-fix launch gate 재검수 기록

- Screen: App Launch Gate (post-fix recheck)
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: N/A - first frame not reached
- Locale: N/A - first frame not reached
- Result: Issue
- Notes:
  - Android 재검수 후 `xcrun simctl launch booted com.ymcompany.lifeapp`로 iOS gate를 다시 확인
  - `launch` 명령은 PID를 반환했지만 process는 약 68ms~82ms 내 종료됐고, 첫 프레임 렌더 전 SpringBoard로 복귀
  - `xcrun simctl spawn booted log show --last 2m --predicate 'eventMessage CONTAINS "FBLPromises" OR process == "lifeapp" OR process == "Runner" OR eventMessage CONTAINS "dyld"'`에서 동일하게 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`가 재보고됨
- Follow-up:
  - item 7 UI 수정과 무관한 iOS simulator launch blocker로 유지
  - iOS visual recheck는 `FBLPromises.framework` embedding/linking 문제 해결 전까지 다시 수행 불가

## 15. 2026-03-10 Account light final self-check recheck

- Screen: Account
- Device: `Pixel_9a` (`Pixel 8 class` surrogate)
- Theme: Light
- Locale: English
- Result: Pass
- Notes:
  - self-check 단계에서 `lib/features/account/account_page.dart` header row를 `Expanded + maxLines: 2 + ellipsis`로 보정한 뒤 Tier 1 harness를 다시 실행
  - `flutter run -d emulator-5554 -t tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod` 재실행 기준 `QA_SCENARIO account_light_en` 진입이 다시 확인됐고, 이전 `A RenderFlex overflowed by 63 pixels on the right.` 로그는 재현되지 않았음
  - adb 정지 캡처는 타이밍 drift로 안정적인 account frame을 보존하지 못했지만, rerun stdout 기준 compact-width overflow는 해소된 것으로 판정
- Follow-up:
  - 없음

## 16. 2026-03-10 iOS Tier 1 visual QA rerun 기록

- Screen: Home
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Issue
- Notes:
  - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`로 Tier 1 harness를 다시 실행
  - launch 자체는 성공했고 `QA_SCENARIO home_light_en -> ... -> account_dark_ko` 순서 로그도 끝까지 진행됨
  - dark 쪽 `home_dark_ko` 캡처에서는 hero, next-action card, progress ring section이 compact width 안에서 안정적으로 표시됐음
  - 그러나 `home_light_en` probe는 hot restart 직후 즉시/0.1초/1초 캡처 세 번 모두 `Timer` focus/sleep 화면으로 떨어졌고, screenshot overlay도 `focus_light_en` 또는 `sleep_light_en`로 표시돼 actual Home light frame을 안정적으로 확보하지 못했음
- Follow-up:
  - iOS Tier 1 rerun 기준 `Home light/en scenario skew`로 분리 추적 필요
  - Tier 1 findings에 포함할지 여부는 Tier 2~3 후속과 함께 판단

- Screen: Timer
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `focus_light_en`, `focus_dark_ko` overlay가 찍힌 캡처 기준 hero card, primary CTA, bottom control row가 compact width 안에 안정적으로 표시됐음
  - Android에서 보였던 DND dialog persistence는 iOS rerun에서 재현되지 않았음
  - rerun stdout에서도 `QA_SCENARIO` 전환 외 추가 overflow/error 로그는 보이지 않았음
- Follow-up:
  - 없음

- Screen: Sleep
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `sleep_light_en`, `sleep_dark_ko` overlay 캡처 기준 수면 준비 hero, main CTA, control row가 화면 밖으로 넘치지 않았음
  - light/dark 모두 typography contrast와 card spacing이 안정적이었음
- Follow-up:
  - 없음

- Screen: Workout
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `workout_light_en`, `workout_dark_ko` overlay 캡처 기준 navigator hero, route chips, activity cards가 compact width 안에서 자연스럽게 정렬됐음
  - CTA hierarchy와 card spacing도 시각적으로 안정적이었음
- Follow-up:
  - 없음

- Screen: Account
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `account_light_en`, `account_dark_ko` overlay 캡처 기준 header, sign-in card, subscription card, language/theme controls가 compact width 안에 안정적으로 표시됐음
  - 이전 Android `account_light_en` overflow와 같은 문제는 iOS rerun에서 재현되지 않았음
- Follow-up:
  - 없음

- Screen: iOS Tier 1 rerun note
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: N/A
- Locale: N/A
- Result: Issue
- Notes:
  - timed capture 파일명과 실제 화면이 일부 어긋나서, 최종 판독은 파일명보다 screenshot 우상단 overlay와 hot restart probe 결과를 기준으로 수행함
  - screenshot roots:
    - `/tmp/ios_tier1_visual_qa_rerun_20260310`
    - `/tmp/ios_tier1_visual_qa_rerun_20260310_pass2`
    - `/tmp/ios_tier1_home_probe`
- Follow-up:
  - iOS Tier 2~3 rerun 전에도 overlay/file timing drift를 전제로 판독해야 함

## 17. 2026-03-10 iOS Tier 2~3 visual QA rerun 기록

- Screen: Community
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - bulk rerun에서 `QA_SCENARIO community_light_en -> ... -> onboarding_dark_ko` 순차 로그를 끝까지 확인했고, dark bulk capture에서는 `community_dark_ko` hero/reward/challenge list가 compact width 안에서 안정적으로 표시됐음
  - timed capture drift로 `community_light_en`이 bulk screenshot에서 반복해서 건너뛰어, `--dart-define=QA_SCENARIO_LABEL=community_light_en` 단일 시나리오로 다시 실행해 light frame을 확보함
  - 단일 probe 캡처 기준 light 쪽에서도 hero card, rewards card, challenge CTA가 overflow 없이 정렬됐음
- Follow-up:
  - 없음

- Screen: Journal
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `journal_light_en`, `journal_dark_ko` 캡처 기준 calendar grid, mood chip, entry card가 compact width 안에 안정적으로 표시됐음
  - Android에서 보였던 compact-width journal overflow는 iOS rerun에서 재현되지 않았음
- Follow-up:
  - 없음

- Screen: Stats
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Issue
- Notes:
  - `stats_light_en` 실행 중 stdout에서 `A RenderFlex overflowed by 0.681 pixels on the right`, `Another exception was thrown: A RenderFlex overflowed by 11 pixels on the right.`가 재현됐음
  - error-causing widget은 `lib/features/stats/stats_page_sections.dart:723` `Row`로 보고됐고, light capture에서도 totals card 우측에 overflow stripe가 직접 보였음
  - 반면 `stats_dark_ko` 캡처는 시각적으로 안정적이었음
- Follow-up:
  - Tier 2~3 findings에 `iOS stats_light_en compact-width overflow`로 분리 필요

- Screen: Cross-domain analytics
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Issue
- Notes:
  - bulk rerun과 단일 probe `--dart-define=QA_SCENARIO_LABEL=cross_domain_light_en` 둘 다에서 light frame이 실제 데이터 대신 skeleton/loading card 상태로 남았음
  - 단일 probe 기준 2초, 7초 후 캡처에서도 `Cross-Domain Dashboard` 상단 filter 아래 metric cards가 계속 placeholder로 유지됐음
  - 반면 `cross_domain_dark_ko` 캡처는 평균 집중/수면/기분 카드와 correlation block이 정상적으로 채워졌음
- Follow-up:
  - Tier 2~3 findings에 `iOS cross_domain_light_en loading persistence`로 분리 필요

- Screen: Backup
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `backup_light_en`, `backup_dark_ko` 캡처 기준 header, primary backup CTA, storage selector가 compact width 안에서 안정적으로 배치됐음
  - Android light overflow와 같은 CTA row 문제는 iOS rerun에서 재현되지 않았음
- Follow-up:
  - 없음

- Screen: Wearable
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - bulk rerun light capture와 단일 probe `--dart-define=QA_SCENARIO_LABEL=wearable_dark_ko` 기준 connect summary card, refresh/disconnect actions, metric cards가 compact width 안에서 안정적으로 표시됐음
  - overflow나 clipped CTA는 보이지 않았고, dark probe에서는 sleep/resting heart rate 값도 정상적으로 채워졌음
- Follow-up:
  - 없음

- Screen: Paywall
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - dark bulk capture와 단일 probe `--dart-define=QA_SCENARIO_LABEL=paywall_light_en` 기준 centered info-state card와 top actions가 compact width 안에서 안정적으로 유지됐음
  - light/dark 모두 subscription info error state가 product card 문법 안에서 표시됐고 overflow는 없었음
- Follow-up:
  - 없음

- Screen: More
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `more_light_en`, `more_dark_ko` 캡처 기준 section title, category cards, icon alignment가 compact width 안에서 안정적으로 표시됐음
  - CTA hierarchy와 spacing도 자연스러웠음
- Follow-up:
  - 없음

- Screen: Schedule
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `schedule_light_en`, `schedule_dark_ko` 캡처 기준 entry cards, delete icons, floating add button이 compact width 안에서 overflow 없이 유지됐음
  - dark 쪽에서도 FAB와 card spacing이 안정적이었음
- Follow-up:
  - 없음

- Screen: Onboarding
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: Light + Dark
- Locale: English + Korean
- Result: Pass
- Notes:
  - `onboarding_light_en`, `onboarding_dark_ko` 캡처 기준 icon, headline/body copy, pager indicator, primary CTA가 compact width 안에서 자연스럽게 정렬됐음
  - light/dark 모두 contrast와 spacing이 안정적이었음
- Follow-up:
  - 없음

- Screen: iOS Tier 2~3 rerun note
- Device: `iPhone 16` (`iPhone 15 class` surrogate)
- Theme: N/A
- Locale: N/A
- Result: Issue
- Notes:
  - timed capture 파일명과 actual screen 사이 drift가 다시 발생해 bulk 캡처만으로는 `community_light_en`, `paywall_light_en`, `cross_domain_light_en`, `wearable_dark_ko` 판독이 부족했음
  - rerun 지원용으로 `tool/android_tier23_visual_qa_app.dart`에 `QA_SCENARIO_LABEL` 필터를 추가했고, 단일 시나리오 probe 후 `dart analyze`에서 `No issues found!`를 확인했음
  - screenshot roots:
    - `/tmp/ios_tier23_visual_qa_rerun_20260310`
    - `/tmp/ios_tier23_light_recheck_20260310`
    - `/tmp/ios_tier23_community_single`
    - `/tmp/ios_tier23_paywall_single`
    - `/tmp/ios_tier23_cross_domain_single`
    - `/tmp/ios_tier23_wearable_dark_single`
- Follow-up:
  - findings 분리 단계에서 실제 product 이슈는 `Stats`, `Cross-domain analytics` 2건만 유지
