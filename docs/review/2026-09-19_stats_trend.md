# 통계 추이의 반복 로딩 수정

최신 확인용 앱은 [종료 알림 통합본 0.9.0 (360927)](2026-09-19_single_timer_alert.md)이다. 아래 360924의 파일과 검사는 당시 이력으로 보존한다.

2026-09-19. 앞선 릴리스 실행에서 운동 합계는 1분인데 추이 카드가 계속 `Loading trends...`로 남은 문제를 수정한다. 새 통계 기능을 추가하지 않는다. 종료 조건은 일·주·월 추이가 조회 결과로 전환되고, 빈 기록과 실패도 로딩을 끝내며, 기존 기록이 있는 릴리스 앱에서 이를 확인하는 것이다.

## 원인과 변경

`_StatsTab`은 빌드마다 `StatsTrendRequest`를 새로 만든다. 이 클래스에 값 비교가 없어 Riverpod family가 같은 기간의 요청도 별개로 취급했다. 조회 완료로 화면이 다시 빌드되면 새 provider를 읽어 다시 로딩하며, 결과가 화면에 도달하지 못했다.

- 요청의 동등성·해시를 `bucket`과 `count`로 정의한다. 같은 요청은 재사용하고 일 7개·주 5개·월 6개 요청은 구분한다.
- 영어 통계의 활동 이름·시간이 좁은 카드에서 넘치는 문제를 텍스트 줄바꿈으로 수정한다.
- 로딩 종료 후 처음 보이는 추이 제목과 표 전환 버튼도 한 줄에 고정하지 않고 폭에 따라 줄바꿈한다.

DB 스키마·집계 계산·알림·공부 실행은 바꾸지 않는다.

## 자동 검사

실제 `StatsPage`를 한국어·영어로 렌더링하는 회귀 검사 6개를 추가했다. 테스트는 저장소 조회 결과만 제어하고 실제 화면과 family 키 처리는 그대로 사용한다.

1. 미완료 조회는 로딩을 표시하고, 완료하면 추이를 표시한다.
2. 일 → 주 → 월 → 일 전환 후에도 각 요청의 조회 횟수가 1회이며 결과를 유지한다.
3. 0분 기록은 빈 기록 안내로, 조회 실패는 오류 안내로 전환한다.
4. 실제 테마·430px 폭에서 두 언어 모두 레이아웃 예외가 없다.

수정 전에는 6개 모두 실패했으며 반복 로딩과 영어 레이아웃 넘침을 확인했다. 수정 후 **6개 모두 통과**, 전체 `flutter analyze --no-pub`도 **문제 없음**. 무한 로딩 회귀가 검사 자체를 오래 붙잡지 않도록 프레임 진행 횟수를 제한했다.

- [수정 전 검사](artifacts/2026-09-19-stats-trend/tests-before.log)
- [수정 후 검사](artifacts/2026-09-19-stats-trend/tests-after.log)
- [정적 분석](artifacts/2026-09-19-stats-trend/analyze.log)

이번에는 위 6개 검사와 전체 정적 분석을 실행했다. 이전 전체 테스트 통과 수를 이번 실행 결과로 세지 않는다.

## 릴리스 앱에서 확인

전용 Android API 34 / ARM64 / 영어 가상기기에서 기존 360923을 **데이터 삭제 없이 360924로 업데이트**했다. 업데이트 전에도 합계 1분과 끝나지 않는 로딩을 재현했다.

| 경로 | 확인 결과 |
|---|---|
| 일별 추이 | 기존 운동 기록 1분, 나머지 날짜 0분 표시 |
| 주별 추이 | 9/14–9/20 구간 1분 표시 |
| 월별 추이 | 2026.09 구간 1분 표시 |
| 월별 표 전환 | 기존 표 전환 버튼 작동, 9월 운동 1분 표시 |
| 일별로 복귀 | 추이 표시 유지, 로딩 재진입 없음 |
| 강제 종료 후 재실행 | 통계에 다시 진입해 기존 운동 1분·일별 추이 표시, fatal crash log 비어 있음 |

[수정 전 화면](artifacts/2026-09-19-stats-trend/before.png), [일별](artifacts/2026-09-19-stats-trend/daily.png), [주별](artifacts/2026-09-19-stats-trend/weekly.png), [월별](artifacts/2026-09-19-stats-trend/monthly.png), [재실행 후](artifacts/2026-09-19-stats-trend/after-restart.png), [실행 결과](artifacts/2026-09-19-stats-trend/android-install-check.json).

이번 가상기기 검사는 기존 합성 운동 기록의 조회·표시에 한정한다. 빈 결과와 저장소 오류는 위 위젯 검사에서 확인했다. 저장·알림 전달을 이번에 새로 검증했다고 해석하지 않는다.

## 최신 확인용 파일

[Android APK 0.9.0 (360924)](../../build/observation/lifeapp-observation-dev-20260919-stats.apk), `com.ymcompany.lifeapp.dev`, `lib/main.dart`.

- **75,345,834 bytes (약 72 MiB)**, dev 릴리스 모드, 기존 개발용 인증서로 서명.
- SHA-256: `fe82e195b7f3a9788ed88d8ac62f2a65222179f4fcd3c99503c43c9b4430659f`.
- `debuggable=false`, debug kernel 없음, ARM64·ARMv7·x86_64 AOT 라이브러리 확인.
- [파일 식별](artifacts/2026-09-19-stats-trend/observation-apk.json), [서명](artifacts/2026-09-19-stats-trend/signature.txt), [빌드 로그](artifacts/2026-09-19-stats-trend/build.log).

Flutter 3.35.3/JDK 17로 [앞선 릴리스 명령](2026-09-19_release_preview.md)의 버전 번호만 360924로 올려 빌드했다. Crashlytics 매핑 업로드는 제외했다. 빌드 성공; 기존 Amazon Appstore SDK의 R8 stack-map 경고는 남는다. 검증 후 debug용 플러그인 등록 설정을 복원했다. 이전 APK는 덮어쓰지 않았다.

## 검증 경계

실제 폰 잠금·알림·오디오, iPhone 서명·설치와 지인의 사용 관찰은 여전히 남아 있다. 이번 수정은 확인된 통계 표시 오류에 한정한다.
