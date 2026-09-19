# Android 릴리스 모드 확인용 앱

최신 확인용 앱은 [종료 알림 통합본 0.9.0 (360927)](2026-09-19_single_timer_alert.md)이다. 아래 360923의 릴리스·알림 복원 검사와 파일은 당시 이력으로 보존한다.

2026-09-19. 최신 첫 사용 안내까지 포함한 코드를 AOT·R8·리소스 축소가 적용된 릴리스 모드로 검증한다. 앱 기능을 추가하거나 운영 서비스를 켜는 작업은 아니다. 공개 출시 및 실제 폰의 검증과 구분한다.

## 발견한 릴리스 전용 오류와 수정

업데이트 설치 직후 `ScheduledNotificationBootReceiver`에서 `TypeToken must be created with a type argument` 예외가 발생해 앱 프로세스가 종료됐다. [수정 전 crash log](artifacts/2026-09-19-release-preview/update-crash-before-fix.log). 알림 목록을 읽는 `flutter_local_notifications 17.2.4`의 Gson 타입 정보가 R8에서 제거된 것이 원인이다.

`android/app/proguard-rules.pro`에 제네릭 Signature와 Gson TypeToken/하위 클래스 보존 규칙을 추가하고 release 빌드에 연결했다. [Gson 공식 문제 해결 안내](https://google.github.io/gson/Troubleshooting.html#illegalstateexception-typetoken-must-be-created-with-a-type-argument)의 해당 규칙을 적용했다. 코드·리소스 축소는 유지하며 의존성 버전을 바꾸지 않는다.

수정 전 360922 APK는 `build/observation/failed/`로 분리하고 사용 불가로 표시했다. 최종 검증 대상은 360923이다.

## 이번 범위

1. 기존 확인용 앱과 같은 dev 패키지의 릴리스 APK를 만든다.
2. APK의 버전·서명·debuggable 여부·AOT 라이브러리를 확인한다.
3. 전용 Android 가상기기의 기존 앱을 업데이트하고 예시 기록 보존을 확인한다.
4. 릴리스 앱에서 기록 저장·타이머 완료·앱 재시작 후 읽기를 확인한다.

이번 빌드는 기존 로컬 Android debug 인증서를 사용하는 **dev 확인용 릴리스 컴파일**이다. 스토어 배포 서명 준비 완료를 뜻하지 않는다. Crashlytics 매핑 업로드 작업은 명시적으로 제외하며 앱의 온라인 기능 opt-in define도 전달하지 않는다.

## 재현 명령

Flutter 3.35.3/JDK 17. 먼저 릴리스용 플러그인 등록 파일을 생성한다. 이 SDK에서는 `--no-pub`가 플랫폼 플러그인 등록 재생성도 생략하므로 이 단계에 넣지 않는다. 의존성 잠금 파일은 변경하지 않았다.

```sh
LIFEAPP_FLUTTER_ROOT=/Users/yumin/.cache/life-app-sdks/flutter-3.35.3 \
tool/flutterw build apk --release --config-only --flavor dev \
  --target lib/main.dart --dart-define=FLAVOR=dev \
  --build-name=0.9.0 --build-number=360923
```

이어서 `android` 디렉터리에서:

```sh
JAVA_HOME=$(/usr/libexec/java_home -v 17) \
LIFEAPP_VERSION_CODE=360923 LIFEAPP_VERSION_NAME=0.9.0 \
./gradlew :app:assembleDevRelease \
  -x :app:uploadCrashlyticsMappingFileDevRelease \
  -Ptarget-platform=android-arm,android-arm64,android-x64 \
  -Ptarget=lib/main.dart -Pbase-application-name=android.app.Application \
  -Pdart-defines=RkxBVk9SPWRldg== -Pdart-obfuscation=false \
  -Ptrack-widget-creation=false -Ptree-shake-icons=true --console=plain
```

`RkxBVk9SPWRldg==`은 `FLAVOR=dev`의 Gradle 전달용 Base64다. 기존 Gradle의 버전 환경 변수와 signing fallback을 사용한다. 운영 키·설정을 바꾸거나 테스트 플러그인을 릴리스 의존성에 추가하지 않는다.

처음 Gradle만 실행한 시도는 debug에서 생성된 `IntegrationTestPlugin` 등록이 남아 실패했다. Flutter 설정을 `--no-pub` 없이 생성해 해결한다. 이는 이번 빌드 절차에서 발견한 문제이며 앱 기능 결함으로 세지 않는다.

## 최종 파일

[릴리스 모드 Android 확인용 APK](../../build/observation/lifeapp-observation-dev-20260919-release.apk), **0.9.0 (360923)**, `com.ymcompany.lifeapp.dev`, `lib/main.dart`. ARM64·ARMv7·x86_64 AOT 라이브러리를 포함한다. 최소 Android 8 / target SDK 36.

- 크기 **75,345,834 bytes (약 72 MiB)**. 이전 360921 debug의 약 170 MiB보다 **57.8% 감소**.
- SHA-256: `7378e33f8f84d2d53ee393d06bf29bb2807671f0effd8e0fe0f0934e85274efc`.
- `debuggable=false`, debug kernel 없음, 기존 360921과 서명 인증서 동일. 이 인증서는 개발용이며 운영 배포 서명이 아니다.
- [파일 식별](artifacts/2026-09-19-release-preview/observation-apk.json), [서명 확인](artifacts/2026-09-19-release-preview/signature.txt), [빌드 로그](artifacts/2026-09-19-release-preview/build.log), [실제 적용 R8 설정](artifacts/2026-09-19-release-preview/r8-configuration.txt).

빌드는 성공했고 기존 Amazon Appstore SDK의 stack-map R8 경고가 남는다. 구매 기능은 이 빌드에서 꺼져 있으며 이번 검증 대상에 포함하지 않았다. 전체 의존성 정비나 운영 구매 검증 완료로 해석하지 않는다.

## 완료한 실행 검사

전용 Android API 34 / ARM64 / 영어 가상기기에 실제 전달할 APK를 설치했다. 설치 파일 해시가 고정 APK와 일치한다. [실행 결과](artifacts/2026-09-19-release-preview/android-install-check.json).

| 확인 | 결과 |
|---|---|
| 업데이트 전 데이터 | 360921 debug에서 `QA_before_release` 예시 식사 저장, 운동 합계 0분 확인 |
| 수정본 업데이트 | 360921 → 오류 재현용 360922 → 수정본 360923 경로. 데이터 삭제 없이 기존 식사 유지, 앱 진입 정상 |
| 릴리스에서 저장 | `QA_release_saved` 예시 식사 추가 저장 |
| 예약 알림이 있는 업데이트 | 1분 운동 타이머 시작 후 같은 360923 APK 재설치. 기존 종료시각 `08:37:47`의 OS 알람 예약 유지, 홈에서 실행 복귀, 남은 시간 계속 감소 |
| 완료·재시작 | 실제 60초 타이머 완료 뒤 운동 합계 1분. 앱 강제 종료 후 재실행해 예시 식사 두 건과 운동 1분 유지 확인. 합계의 중복 증가는 없음 |
| 충돌 재검사 | 수정본 설치 이후 fatal crash 및 수집한 런타임 오류 표식 없음 |

알림 허용·정확한 알람 권한은 전용 가상기기에서 허용한 상태다. 예약 복원은 OS alarm dump의 종료시각을 대조했다. 알림이 종료시각에 실제 화면에 표시됐는지는 별도로 판정하지 않았다. 합계 1분 유지 검사는 DB의 모든 개별 행 ID를 검사한 것과 구분한다. 강제 종료 테스트도 실제 폰의 잠금·절전·재부팅 검사를 대신하지 않는다.

근거: [업데이트 전 알람](artifacts/2026-09-19-release-preview/alarms-before-update.txt), [업데이트 후 알람](artifacts/2026-09-19-release-preview/alarms-after-update.txt), [복귀한 타이머](artifacts/2026-09-19-release-preview/timer-after-update.png), [재시작 후 식사](artifacts/2026-09-19-release-preview/meal-after-restart.png), [재시작 후 통계](artifacts/2026-09-19-release-preview/stats-after-restart.png).

Android Gradle 및 ProGuard 설정만 수정했다. 이번 변경의 검증은 실제 축소 빌드와 설치·업데이트·저장 경로로 수행했으며, 이전 Dart 테스트 수를 새 실행 결과로 재사용하지 않았다.

## 검증 경계

실기기 잠금·알림·오디오, iPhone 서명·설치, 실제 사용자 관찰은 남아 있다. 이번에는 배포·메시지 발송·원격 업로드를 수행하지 않는다. 앞선 [전체 자동 검사 488 통과/skip 1](2026-09-19_daily_preview.md), [첫 안내 수정 관련 7개 검사](2026-09-19_first_use_clarity.md)와 이번 릴리스 모드 검사를 구분한다.
