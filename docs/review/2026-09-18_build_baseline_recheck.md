# 기획 후 Flutter 기준선 재점검

- Status: Complete — 기준선 재점검 완료. 오류 수정·실기기 검증은 미실시
- Owner: Engineering / Product
- Last Updated: 2026-09-18
- Related: [이전 진단](2026-09-18_project_assessment_and_planning.md), [실행 계획](../strategy/2026-09_lifebuddy_delivery_plan.md), [하루 통합 범위](../strategy/2026-09_lifebuddy_day_spec.md)

> 아래는 수정 전 기록이다. 이어서 수행한 환경·테스트·Android 의존성 수정과 최신 결과는 [A01 첫 수정 묶음](2026-09-18_build_repair.md)을 참조한다.

## 1. 대상과 변경 보존

검사 대상은 HEAD `1bcd219`를 기반으로 한 현재 작업 트리다. 시작 시 `git status --porcelain` 항목은 28개이며 모두 문서 변경/미추적 문서 경로였다. staged diff는 없었다. 이전 진단의 ‘2,453개 변경·vendor staged’는 당시 기록이며 현재 상태로 재사용하지 않는다.

이번 작업은 기준선 재점검과 다음 수정 순서 구체화다. 앱 코드·테스트 기대값·의존성 버전을 수정하거나 전역 Flutter/JDK 설정을 바꾸지 않았다. 분석·테스트·빌드는 `--no-pub`로 수행했으며 clean이나 의존성 업그레이드를 실행하지 않았다. 기존 빌드 캐시를 사용하므로 clean build 성공/실패라고 표현하지 않는다.

## 2. 환경

| 항목 | 확인된 값 |
|---|---|
| 로컬 Flutter | 3.40.0-0.2.pre, beta, framework ebde138e38 |
| Dart | 3.11.0-200.1.beta |
| CI Flutter | `.github/workflows/ci.yml`의 3.35.3 |
| Android SDK | doctor 출력 36.1.0-rc1 |
| 기본 Java | OpenJDK 25 |
| 설치된 별도 Java | Temurin 17.0.17 등 |
| Gradle wrapper | 8.13 |
| Xcode / CocoaPods | 16.4 / 1.16.2 |

`flutter doctor -v`는 도구 설치 검사를 통과했지만 앱의 빌드/실기기 동작을 보증하지 않는다. 이번 doctor에서 사용 가능한 모바일 실행 기기는 확인되지 않았다. 실제 iOS/Android 앱 실행·권한·잠금·알람 검증은 수행하지 않았다.

## 3. 실행 결과

| 검사 | 결과 | 의미 |
|---|---|---|
| `flutter analyze --no-pub` | 실패: error 8개, info 113개 | 오류는 접근성 안내 테스트의 이전 인자 사용 |
| `flutter test --no-pub --reporter expanded` | 168 통과, 4 실패, 1 skip | 이전 진단과 같은 실패 분류. 성공 테스트만으로 기록 정확성을 보증하지 않음. skip은 `journal_calendar_test.dart`의 명시적 `skip: true` 사례 |
| `flutter build apk --debug --no-pub` | 실패: `IllegalArgumentException: 25` | 기본 JDK 환경에서 Kotlin 도구의 Java 버전 파싱 실패 |
| Android JDK 17 임시 지정 재시도 | 실패: `:app:checkDevDebugAarMetadata` | Java 버전 문제를 지나간 뒤 Glance 라이브러리의 compileSdk/AGP 요구 충돌 확인 |
| `flutter build ios --simulator --debug --no-pub --no-codesign` | 성공: Xcode build 467.0초, `build/ios/iphonesimulator/Runner.app` 생성 | 기본 구성 시뮬레이터 빌드. 설치/실행·서명/실기기·flavor 전체·배포 검사는 미실시 |

Android의 초기 원인은 별도로 `android/./gradlew help --stacktrace`를 실행해 `org.jetbrains.kotlin.com.intellij.util.lang.JavaVersion.parse`에서 `IllegalArgumentException: 25`가 발생하는 것으로 좁혔다. 앱의 Dart 기능 오류라고 분류하지 않는다. JDK 17 재시도는 이 지점을 통과했지만 별도의 의존성 문제에서 실패했다.

### Android에서 추가로 확인한 의존성 문제

현재 앱은 compileSdk 36·AGP 8.12.0을 사용한다. 빌드가 선택한 `androidx.glance:glance-appwidget:1.3.0-alpha02`는 AAR 메타데이터 검사에서 compileSdk 37 이상·AGP 9.1.0 이상을 요구했다. `pubspec.lock`의 `home_widget`은 0.9.0으로 고정되어 있지만, 설치된 해당 플러그인의 `android/build.gradle:54`는 Glance를 `1.+`로 선언한다. Dart 패키지 lock만으로 이 네이티브 전이 의존성 버전이 고정되는 것은 아니다.

`./gradlew :app:dependencyInsight --dependency androidx.glance:glance-appwidget --configuration devDebugRuntimeClasspath`에서도 `project :home_widget (requested ...:1.+)` → `1.3.0-alpha02` 경로를 확인했다. 최초 조회의 `debugRuntimeClasspath`는 이 flavor 구성에 존재하지 않아 `devDebugRuntimeClasspath`로 바로잡았다.

다음 수정에서는 실제 필요한 위젯 API를 확인한 뒤 호환 가능한 버전 제약/잠금 또는 플러그인 갱신을 결정한다. 단순히 에러 안내대로 AGP·SDK 전체를 먼저 올리는 것을 기본 해법으로 삼지 않는다. 여기서는 특정 대체 버전의 호환성을 시험하거나 Gradle 설정을 수정하지 않았다.

iOS 빌드는 UIScene lifecycle 지원 관련 도구 안내를 출력했지만 실패하지 않았다. 이 성공을 AlarmKit 구현이나 최신 OS의 전체 동작 검증으로 해석하지 않는다. Android는 첫 AAR 검사 실패 이후의 문제까지 모두 확인한 상태가 아니다.

### 실패한 테스트의 처리 방향

| 파일 | 확인된 실패 | 필요한 수정 |
|---|---|---|
| `test/services/timer_announcer_test.dart` | 101/102/110/148행의 `context` 전달, 구현은 필수 `textDirection` 사용 | 실제 계약에 맞게 전달하며 방향·안내 간격·중복 억제 검증 유지 |
| `test/features/timer/sleep_analysis_card_test.dart` | `No Sleep Analysis Data` 텍스트 없음 | 현재 빈 상태와 새 수면 기획의 의미 확인 후 사용자 메시지 검증 |
| `test/features/life_buddy/life_buddy_page_test.dart` | `Card` 위젯 4개 기대, 실제 0개 | 카드 개수보다 기분/레벨/행동 표시 등 의미 있는 동작 기준으로 변경 |
| `test/features/account/account_page_widget_test.dart` | `Timer accuracy samples` 텍스트 없음 | 실제 표시 조건·현지화·무료/유료 흐름을 확인하고 기대값 수정 |

컴파일 실패 한 파일이 실패 4건 중 하나다. 분석 오류 8개를 테스트 실패에 더해 12개 기능 장애로 세지 않는다. 이번 재점검은 실패를 기록했으며 기대값 변경으로 검사를 통과시키지 않았다.

## 4. 첫 작동 흐름에 앞서 처리할 코드 문제

다음은 코드로 다시 확인한 경로이며 실기기 재현 완료와 구분한다.

| 우선 | 근거 | 영향과 완료 조건 |
|---|---|---|
| P0 실행 시간 기록 | `timer_controller.dart`의 `_start`는 재개 시 `segmentStartedAt`을 현재로 설정하고 `_recordSession`은 이 시각을 저장 시작으로 사용 | 일시정지 전 실행분이 기록에서 빠질 수 있음. 실행 누적·벽시계·휴식 구분 후 10분 실행→5분 정지→15분 실행=25분 기록을 재현/검증 |
| P0 캐릭터 저장 | `services/db.dart`의 Isar 스키마 목록에 `LifeBuddyStateLocalSchema` 없음; `LifeBuddyRepository.ensure`는 해당 컬렉션 조회 | 기본 캐릭터 연결 전에 신규/기존 DB 열기→저장→재실행 검증. 스키마 추가와 기존 데이터 보존을 함께 확인 |
| P1 기존 기록 조회 | `session_repository.dart`의 `watchAll/watchInRange`가 초기 이벤트 없는 `query.watch()` 사용 | 기록이 이미 있는 재진입에서 즉시 조회되는지 재현하고 보완 |
| P1 첫 사용 권한 | `main.dart`는 `runApp` 전 `NotificationService.init()` 호출; 서비스 초기화에서 알림 권한 요청 | 서비스 준비와 사용자 권한 요청 분리. 알림 거절에도 첫 루틴 실행 가능하도록 검증 |
| P1 새 기획 연결 | 실제 홈은 `HomeDashboardTab`; `LifeBuddyPage` 앱 진입 호출·`addExperience` 호출 연결 미확인 | 여러 홈을 동시에 고치지 않고 활성 홈 하나에서 선택→실행→기록→재방문 연결. 기존 성장 경제 전체를 첫 범위에 넣지 않음 |

타이머 테스트에는 시작/정지 시 브리지 호출 확인이 있지만 이번에 읽은 테스트에서 위 누적 실행 시간 사례를 확인하지 못했다. 현재 168개 통과 결과로 이 문제를 해결됐다고 처리하지 않는다. 다음 수정에서는 먼저 실패하는 회귀 사례를 만들고 변경한다.

## 5. 재사용 지도와 첫 수정 묶음

| 대상 | 처리 |
|---|---|
| `timer_controller`, `timer_state`, `timer_plan` | 실행 기반 재사용. 시간 기록과 복원 경계부터 바로잡기 |
| `timer_dependencies`의 플랫폼 브리지 | 테스트 대체와 플랫폼 분리 기반 유지 |
| `SessionRepository`, Isar 모델 | 로컬 기록 기반 재사용. 스키마·초기 조회·실제 시간 계약 보완 |
| `HomeDashboardTab`, 공통 디자인·현지화 | 활성 진입점을 활용해 오늘 카드/다음 행동 연결 |
| LifeBuddy 모델·표현 | 기본 동반자 표현 재사용 검토. 미기록 건강 판정·퀘스트/상점/원격 보상은 기본 흐름과 분리 |
| 식품 분석·실제 코스·OS 기상 알람 | 이번 검사로 구현/제공 가능성을 확정하지 않음. 각 기술 검증·콘텐츠 준비가 별도로 필요 |

권하는 수정 순서:

1. A01: 재현 가능한 Flutter/JDK 기준 선택, CI와 정렬, Android 위젯 전이 의존성의 버전 제약 정리, 현재 실패 테스트를 실제 계약에 맞춰 복구. info까지 포함한 CI 통과 조건도 명시.
2. A16/A05: 타이머 누적 시간·중복 기록·재실행 복원, 기록 초기 조회를 회귀 테스트와 함께 수정.
3. A05/A12: 캐릭터 저장소와 최소 상태 연결. 신규/기존 DB 보존 확인.
4. A04: 앱 시작 권한 요청 분리와 활성 홈 하나에서 첫 실행/기록/재사용 연결.

2~4의 기술 작업은 사용자가 선택할 영역에도 공통 기반이지만, 공부 추천 수요나 공개 출시 범위 확정을 뜻하지 않는다. 프레임워크 전면 교체 대신 이미 있는 실행·저장 경계를 정비하는 안을 유지한다. 전면 UI 재작성·전체 기능 삭제·서버 배포를 이번 진단의 결과로 자동 실행하지 않는다.

## 6. 실행 근거 보관

이번 명령의 원본 로그는 임시 작업 폴더 `/tmp/life-app-baseline-zzO25w/`에 있다: `analyze.log`, `test.log`, `android-build.log`, `gradle-help.log`, `android-jdk17-build.log`, `glance-dependency-dev.log`, `ios-build.log`. 임시 파일은 장기 보존을 보장하지 않으므로 명령·환경·핵심 결과를 이 문서에 남긴다.

서버 테스트·Rules·실결제·OS 알람·DB 마이그레이션·누적 시간 회귀·실기기 QA는 이번 재점검에서 실행하지 않았다. 이전 검사 결과를 새로 수행한 것처럼 기재하지 않는다.


## 7. 종료 상태와 다음 작업

기준선 재점검은 완료했다. 분석/테스트 실패와 Android 빌드 실패는 미해결 상태이며, iOS 기본 시뮬레이터 빌드는 성공했다. 다음 수정 묶음은 A01의 환경·네이티브 의존성·기존 테스트 복구다. 이후 누적 실행시간 회귀와 캐릭터 저장소를 보완한다. 실제 사용자 관찰과 최초 공개 기능 선정은 별도 진행한다.

검사 종료 시 앱 코드·테스트·pubspec/lock·Android/iOS 추적 파일 변경은 없었고, 이번 작업에서 문서만 추가/갱신했다. 기존 README/TODO/기획 문서의 미커밋 변경과 Git 인덱스는 보존했다. 빌드 캐시와 생성 산출물은 남겨 두었다.
