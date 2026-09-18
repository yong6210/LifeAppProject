# A01 첫 수정 묶음: 개발 환경과 기존 검사 복구

- Status: Complete — 첫 복구 묶음의 분석·테스트·dev 플랫폼 빌드 통과. A01 전체 출시 검증은 남음
- Date: 2026-09-18
- Base: HEAD `1bcd219`와 기존 미커밋 기획 문서
- Related: [수정 전 기준선](2026-09-18_build_baseline_recheck.md), [실행 계획](../strategy/2026-09_lifebuddy_delivery_plan.md)

## 변경 이유와 범위

새 기능을 구현하기 전에 기존 앱을 같은 환경에서 분석·테스트·빌드할 수 있도록 복구한다. 시작 시 기획 문서 변경은 보존했고 Git 인덱스·전역 Flutter/JDK 설정은 변경하지 않았다. 이번 수정은 제품 수요나 실기기 신뢰성을 검증한 결과가 아니다.

### 개발 환경

- `.flutter-version`에 기존 CI 버전인 Flutter 3.35.3을 고정했다. 로컬 검증용 SDK는 기존 전역 beta를 덮어쓰지 않고 `/Users/yumin/.cache/life-app-sdks/flutter-3.35.3`에 별도 설치했다. 공식 Flutter 저장소의 태그 3.35.3, framework `a402d9a437`, Dart 3.9.2다.
- `tool/flutterw`는 Flutter 버전을 검사하고 JDK 17을 선택한다. 다른 SDK라면 설명과 함께 실패한다. 다른 컴퓨터에서는 `LIFEAPP_FLUTTER_ROOT`와 필요한 경우 `LIFEAPP_JAVA_HOME`을 지정한다. 설치 위치 자체는 프로젝트 설정에 하드코딩하지 않았다.
- `android/gradle/gradle-daemon-jvm.properties`에도 JVM 17 조건을 지정해 IDE의 Java 선택이 달라도 Gradle은 설치된 17을 사용하도록 했다. JDK 자동 다운로드는 구성하지 않았다. [Gradle JVM 선택 문서](https://docs.gradle.org/current/userguide/gradle_daemon.html#sec:daemon_jvm_criteria)를 따랐다.
- `.github/workflows/ci.yml`도 같은 버전 파일과 JDK 17, wrapper를 사용한다. SDK 버전을 캐시 키에 포함하고 `pub get --enforce-lockfile`로 암묵적인 lock 변경을 방지한다. 원격 CI는 실행하지 않았다.
- 기존 lock은 로컬 beta의 SDK 고정 의존성을 포함해 stable에서 그대로 사용할 수 없었다. `matcher`, `material_color_utilities`, `meta`, `test`, `test_api`, `test_core` 6개만 3.35.3의 해석 결과로 맞췄다. 앱 직접 의존성의 일괄 업그레이드는 하지 않았다.

### Android

`home_widget 0.9.0`의 `androidx.glance:glance-appwidget:1.+`가 1.3.0-alpha02를 선택하면서 compileSdk 37/상위 AGP를 요구했다. 앱과 플러그인 모듈 모두에 strict 1.1.1 제약을 추가했다. `dependencyInsight`에서 Glance와 protobuf 관련 전이 모듈까지 1.1.1 선택을 확인했다. pub cache를 수정하지 않았다.

1.1.1은 현재 최신 버전이라는 의미가 아니라 기존 도구 체계에서 검증할 고정 버전이다. 위젯 플러그인·AGP를 올릴 때 이 제약을 함께 재검토한다. [Android 공식 Glance 릴리스 기록](https://developer.android.com/jetpack/androidx/releases/glance)을 참고했다.

### 테스트와 분석

- 접근성 안내 테스트를 현재 `textDirection` 인자에 맞추고 전달 방향을 검증한다. 각 테스트 뒤 접근성 플래그도 복원한다.
- 수면 빈 상태는 제목과 설명을 함께 렌더링하는 현재 UI의 두 문구를 확인한다.
- 캐릭터 화면은 카드 구현 개수 대신 레벨 5, 집중 보너스 10%, 수면 보너스 5% 표시를 확인한다. 기존 보상 호출 검증은 유지한다.
- 계정 화면은 스크롤 후 진단 설명·공유 아이콘을 확인한다. 현재 assertion과 맞지 않던 프리미엄 upsell 테스트 이름도 수정했다.
- analyzer의 const/import 지적을 수정했다. 검사 규칙, 실패 기준, 테스트 skip 수를 완화하지 않았다.

## 검증 결과

실제 기기에서 앱을 실행한 결과가 아니다. 플랫폼 빌드에는 기존 캐시를 사용한다.

| 검사 | 결과 |
|---|---|
| 수정 대상 4개 테스트 파일, 기존 beta SDK | 13 통과 |
| 전체 테스트, Flutter 3.35.3 | 173 통과, 0 실패, 기존 skip 1 |
| 엄격한 전체 analyze | `No issues found`, 0 error/warning/info |
| Android dev debug APK | 최종 상태 성공, 14.1초(캐시), `build/app/outputs/flutter-apk/app-dev-debug.apk` |
| iOS dev debug simulator | 성공, Xcode 512.8초, `build/ios/iphonesimulator/Runner.app` |
| lock 재현 | `pub get --enforce-lockfile` 성공 |
| Java 25 환경에서 Gradle 선택 | Launcher 25 / Daemon 조건 17, dependencyInsight 성공 |
| SDK 버전 불일치 방지 | 전역 beta 입력 시 wrapper가 예상 버전 안내 후 차단 |

iOS 산출물의 bundle ID는 `com.ymcompany.lifeapp.dev`, 실행 바이너리는 arm64/x86_64 시뮬레이터용임을 확인했다. Android APK는 약 170MB의 debug 산출물이다. `git diff --check`와 wrapper의 `bash -n`도 통과했다. iOS/macOS 추적 파일 변경은 없었다. Gradle/플러그인 네이티브 deprecation 경고는 남지만 이번 dev 빌드를 막지는 않았다.

기존 skip은 `test/features/journal/journal_calendar_test.dart`의 상세 시트 테스트다. 이번에 추가하거나 통과로 계산하지 않았다.

재현 명령은 [README](../../README.md#development-toolchain)에 있다. 임시 원본 로그는 `/tmp/life-repair-*.log`이며 장기 보존을 보장하지 않는다. 핵심 결과는 이 문서에 남긴다.

iOS 빌드 중 디스크 공간 확보를 위해 앞선 기본 시뮬레이터 기준선 검사의 `build/ios/Debug-iphonesimulator`와 해당 Runner DerivedData의 `Pods.build/Debug-iphonesimulator`, `Runner.build/Debug-iphonesimulator` 중간 산출물만 정리했다. 소스·기존 prod 산출물·이번 dev 산출물·공유 SDK는 삭제하지 않았다. 앞선 기준선 명령을 다시 실행하면 이 중간 파일들은 재생성된다.

## 남은 범위

- A01의 첫 복구 묶음과 전체 출시 검증을 구분한다. dev 외 flavor와 release 서명/패키징, 원격 CI 전체 matrix는 아직 재검증하지 않았다.
- 실기기 실행·기상 알람·오디오의 잠금/종료/절전 동작은 A02에서 별도 검증한다.
- 타이머 일시정지/재개 전후 실제 누적 시간, 복원·중복 기록, 캐릭터 저장소 등록은 다음 수정 묶음이다.
- 사용자 관찰·반복 사용·과금 수요는 미검증이며, 이번 코드 검사 통과로 대체하지 않는다.
