# 하루 흐름 일반 Android 확인용 앱

후속: 첫 안내·운동 시간 표시를 고친 [확인용 APK 360921](2026-09-19_first_use_clarity.md)을 최신 사용 확인에 쓴다. 아래 360920 파일과 검사 근거는 당시 이력으로 보존한다.

2026-09-19. 공부·하루·취침·식사·직접 운동·홈 실행 복귀를 포함하는 일반 앱을 고정 파일로 만들었다. 이번 묶음은 기능 추가 없이 현재 구현을 실제 사용 확인에 넘기는 준비다. 출시·실기기·사용자 검증 완료를 뜻하지 않는다.

## 파일 식별

- [APK](../../build/observation/lifeapp-observation-dev-20260919-daily-flow.apk): `lifeapp-observation-dev-20260919-daily-flow.apk`
- 패키지 `com.ymcompany.lifeapp.dev`, `0.9.0 (360920)`, dev debug, 정상 진입점 `lib/main.dart`.
- Android min SDK 26 / target SDK 36.
- 크기 **178,515,624 bytes**, SHA-256 **`e1c0a3a830a3e2c86632289b950a281c6bc8e88f20b0ebe71b9bba6410ef6a7c`**.
- [기계 판독 식별값](artifacts/2026-09-19-daily-preview/observation-apk.json), [APK 서명 확인](artifacts/2026-09-19-daily-preview/signature.txt).
- 기준 HEAD `355d74044103bccddb815c51e3fed33eb6c74e05`에 이번 작업 디렉터리의 미커밋 변경을 포함한다. HEAD만 체크아웃한 빌드와 같지 않다.

이전 day-sleep 및 focus-help 파일은 보존했다. 이번 APK는 일반 앱이며 테스트 데이터를 자동 생성·삭제하는 통합 검사 진입점을 사용하지 않는다. 기본 온라인 서비스 opt-in define은 전달하지 않았다. 계정·동기화·구매·원격 진단 등이 꺼져 있지만 무통신 앱이라는 보장은 아니다.

## 빌드와 검사

Flutter 3.35.3, Java 17 및 저장소 래퍼를 사용했다.

```sh
LIFEAPP_VERSION_CODE=360920 LIFEAPP_VERSION_NAME=0.9.0 \
LIFEAPP_FLUTTER_ROOT=/Users/yumin/.cache/life-app-sdks/flutter-3.35.3 \
tool/flutterw build apk --debug --flavor dev --target lib/main.dart \
  --dart-define=FLAVOR=dev --build-name=0.9.0 --build-number=360920 --no-pub
```

Android Gradle은 자체 `LIFEAPP_VERSION_CODE/NAME`을 읽으므로 Flutter의 `--build-number`만 지정하면 날짜 기본값이 남는다. 이번에는 위 환경 변수도 전달하고 실제 APK manifest와 설치된 패키지의 `360920`을 대조했다. 프로젝트의 버전 정책은 변경하지 않았다.

| 검사 | 결과·근거 |
|---|---|
| 전체 자동 검사 | **488 통과 / 기존 skip 1**. [tests.log](artifacts/2026-09-19-daily-preview/tests.log), `tool/flutterw test --no-pub --reporter expanded` |
| 정적 분석 | 문제 없음. [analyze.log](artifacts/2026-09-19-daily-preview/analyze.log) |
| 일반 dev debug APK 빌드 | 통과. [build.log](artifacts/2026-09-19-daily-preview/build.log) |
| 최신 기능 포함 여부 | APK 안 Dart kernel에서 홈 실행 복귀·식사·운동·취침 식별자를 확인. [compiled-features.json](artifacts/2026-09-19-daily-preview/compiled-features.json). 기능 동작 검사를 대체하지 않음 |
| 전달할 파일의 설치·기동 | 전용 Android API 34 / 영어 가상기기 새 설치 성공, cold launch 정상, 초기 안내 완료 후 홈 진입. [설치 파일 해시 대조](artifacts/2026-09-19-daily-preview/android-install-check.json)로 전달할 APK와 동일함을 확인 |
| 같은 APK의 주요 진입 | 홈 → 식사 기록, 운동 기록 → 내 운동 타이머, 취침 계획, 아침 수면 기록, 취침 소리, 일정 화면을 열고 되돌아오기 확인. 아래 화면·UI 기록 |

파일 자체의 검사는 정상 시작과 주요 화면 진입 범위다. 이번 APK에서 전체 CRUD·시간 경과 여정을 재실행한 것으로 세지 않는다. 같은 소스의 앞선 Android/iOS 실제 main 통합 검사 근거는 [하루·취침](2026-09-19_day_sleep_journey.md), [식사](2026-09-19_meal_records.md), [직접 운동](2026-09-19_personal_workout.md), [홈 실행 복귀](2026-09-19_home_execution.md)에 있다.

## 화면과 남은 일

- [초기 안내](artifacts/2026-09-19-daily-preview/android-launch.png), [홈의 하루 진입 버튼](artifacts/2026-09-19-daily-preview/android-home.png).
- [식사 기록](artifacts/2026-09-19-daily-preview/android-meal.png), [운동 기록](artifacts/2026-09-19-daily-preview/android-workout.png), [내 운동 준비](artifacts/2026-09-19-daily-preview/android-personal-workout.png).
- [취침 계획](artifacts/2026-09-19-daily-preview/android-bedtime.png), [아침 기록](artifacts/2026-09-19-daily-preview/android-sleep-report.png), [취침 소리](artifacts/2026-09-19-daily-preview/android-bedtime-sound.png), [일정](artifacts/2026-09-19-daily-preview/android-schedule.png).

영어 운동 준비 화면에서 긴 전체 시간 입력 라벨 끝이 말줄임 처리된다. 입력·준비 버튼은 보이지만 글자 크기별 단위/범위 이해는 관찰 항목으로 남긴다. 이번 포장 작업에서 기능·레이아웃 범위를 넓히지 않았다.

다음은 [하루 흐름 첫 사용 확인](../strategy/2026-09_daily_flow_observation.md)의 실제 폰 확인과 관심 영역 한 가지의 짧은 관찰이다. 각 영역의 기능 추가는 멈추고 실행을 막는 문제를 우선 수정한다. 실기기 잠금·알림·오디오, 실제 사용자 반응과 재사용은 미실시다. 최신 iPhone 실기기 앱은 서명·설치 준비가 남아 있다. 이번에는 외부 배포·메시지 발송·사용자 모집을 수행하지 않았다.
