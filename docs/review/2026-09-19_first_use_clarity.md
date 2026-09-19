# 첫 사용 안내와 운동 시간 표시 수정

후속: 최신 사용 확인에는 [종료 알림 통합 APK 360927](2026-09-19_single_timer_alert.md)을 사용한다. 아래 360921 debug 파일은 이전 검사 이력으로 보존한다.

2026-09-19. 기존 확인용 앱의 첫 안내는 기본 빌드에서 꺼진 로그인·동기화를 바로 사용할 수 있는 것처럼 설명하고, 일부 데이터만 포함하는 백업을 ‘전체 백업’으로 표현했다. 영어 운동 준비 화면에서는 긴 입력 라벨의 단위·범위가 잘렸다.

## 변경 범위와 종료 조건

- 한국어·영어 첫 안내를 현재 제공하는 일정·공부·운동·식사·취침 준비 경로로 수정했다.
- 데이터 안내는 기본 기기 저장과 백업의 제한된 범위를 설명한다. 클라우드 동기화 아이콘을 저장소 아이콘으로 바꿨다.
- 초기 루틴은 타이머 기본값 예시이며 일정·알림을 생성하지 않는다고 명시했다. 각 예시의 실제 집중·휴식 분을 표시하고, 하단 시작 버튼으로 현재 기본값을 유지할 수 있다고 안내한다.
- 운동 시간은 짧은 ‘전체 시간 (분)’ 라벨과 줄바꿈 가능한 ‘준비·휴식 포함, 1~180분’ 도움말로 나눴다.

저장·타이머·권한 동작이나 기능 범위는 바꾸지 않았다. 종료 조건은 기존 관련 검사 통과, 한국어·영어 큰 글자의 실제 Android 화면 확인, 수정본 APK 식별이다. 이번 안내 수정을 이유로 각 영역의 추가 기능을 열지 않는다.

## 검사

- 기존 온보딩·개인 운동 위젯 검사 **7개 통과**. [tests.log](artifacts/2026-09-19-first-use/tests.log). 운동 검사는 한국어·영어, 폭 320, 글자 배율 1.3에서 검증·중복 준비 차단·기존 실행 충돌 시 입력 보존을 확인한다.
- 정적 분석 문제 없음. [analyze.log](artifacts/2026-09-19-first-use/analyze.log).
- 일반 dev debug APK 빌드 통과. [build.log](artifacts/2026-09-19-first-use/build.log). APK에 들어간 한국어·영어 ARB가 작업 소스와 일치하는지도 대조했다.
- 앞선 전체 488개 통과/skip 1은 [이전 버전 검사](2026-09-19_daily_preview.md)다. 이번 수정 후 전체를 다시 실행한 것으로 세지 않는다.

전용 Android API 34 가상기기에서 같은 고정 APK로 한국어·영어, 시스템 글자 배율 **1.3**을 확인했다. 초기 안내 3페이지 → 기본값 유지로 홈 진입 → 운동 기록 → 내 운동 타이머까지 통과했다. 두 언어의 시간 단위와 범위가 모두 보인다. [설치 APK 해시 대조·실행 확인](artifacts/2026-09-19-first-use/android-install-check.json).

- 저장 안내: [한국어](artifacts/2026-09-19-first-use/ko-storage.png), [영어](artifacts/2026-09-19-first-use/en-storage.png).
- 초기 기본값 안내: [한국어](artifacts/2026-09-19-first-use/ko-presets.png), [영어](artifacts/2026-09-19-first-use/en-presets.png).
- 운동 시간: [한국어](artifacts/2026-09-19-first-use/ko-workout.png), [영어](artifacts/2026-09-19-first-use/en-workout.png).

이번 iOS 네이티브 화면 검사는 재실행하지 않았다. 기존 Android QA 전용 설치의 합성 상태만 초기화했으며 개인 폰 데이터는 변경하지 않았다.

## 수정본 파일

[Android APK](../../build/observation/lifeapp-observation-dev-20260919-first-use.apk), `0.9.0 (360921)`, `com.ymcompany.lifeapp.dev`, dev debug, `lib/main.dart`.

- 크기: **178,559,012 bytes**.
- SHA-256: `675aee056a6bd3620d26ce94a2cba9b0f1d6ddf5388419db66eb4b1f4c624d18`.
- [파일 식별](artifacts/2026-09-19-first-use/observation-apk.json), [서명 검사](artifacts/2026-09-19-first-use/signature.txt).
- 이전 `daily-flow` APK 360920은 보존했다. 최신 사용 확인에는 이번 `first-use` 파일을 사용한다.

[짧은 사용 확인표](../strategy/2026-09_daily_flow_observation.md)의 범위와 종료 조건은 유지한다. 연결된 Android 실기기가 없고 iPhone/iPad도 오프라인이었다. 실제 폰의 잠금·알림·오디오, 실제 사용자 반응과 iPhone 서명·설치는 여전히 남아 있다.

재현 빌드:

```sh
LIFEAPP_VERSION_CODE=360921 LIFEAPP_VERSION_NAME=0.9.0 \
LIFEAPP_FLUTTER_ROOT=/Users/yumin/.cache/life-app-sdks/flutter-3.35.3 \
tool/flutterw build apk --debug --flavor dev --target lib/main.dart \
  --dart-define=FLAVOR=dev --build-name=0.9.0 --build-number=360921 --no-pub
```
