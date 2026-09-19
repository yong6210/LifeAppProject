# 타이머 종료 알림의 전달 경로 통합

현재 확인용 앱은 [기본 진입 정리 APK 360928](2026-09-19_main_entries.md)이다. 아래 360927은 당시 알림 검사 이력이다.

2026-09-19. 이전 검사에서 OS 예약 알림 ID 4200과 앱 즉시 완료 알림 ID 1001이 연달아 관측됐다. 화면에 최종 한 개가 남더라도 두 번 게시되는 구조여서 추가 울림 가능성이 있었다. 이번 범위는 이 두 번째 전달 경로를 없애고, 자연 종료 시 OS 예약 알림을 유지하는 것이다.

## 변경

- 자연 종료는 기존 OS 예약이 전달을 담당한다. 앱이 별도 즉시 완료 알림을 보내지 않는다.
- 마지막 구간이 실제 종료 시각에 도달한 경우에만 해당 종료 예약/표시 ID를 정리 대상에서 제외한다. 이전 구간과 주변 예약은 정리한다.
- 정지·초기화·수동 건너뛰기·새 실행 준비에서는 기존 취소를 유지한다.
- 늦게 복원한 실행도 완료 알림을 다시 만들지 않는다. 사용자가 이미 지운 알림 역시 다시 게시하지 않는다.
- 예약 본문을 ‘곧 완료’에서 ‘설정한 시간이 끝남’으로 정정한다. 기록 저장 성공이나 실제 운동 수행 완료를 뜻하지 않는다.

예약 실패·권한 부족은 실행 중 기존 상태 안내를 따른다. 완료 시점에 별도 즉시 알림으로 우회하지 않는다. 알림이 보이지 않아도 기록 저장·실행 종료는 계속 처리한다. OS 권한이나 절전 정책을 우회하는 새 기능은 추가하지 않는다.

## 자동 검사

수정 전 회귀 검사에서 알림 경합·늦은 복원의 7개 검사가 실패했다. 수정 후 기존 타이머 전체와 Android/iOS 알림 서비스·상태 카드 검사를 포함해 **82개 통과**했다.

- OS 게시가 앱 정리보다 빠르거나 느린 두 순서, 공부와 직접 운동 각각 한 번 게시.
- 이미 게시/삭제한 알림을 둔 만료 실행 복원에서 재게시 없음.
- 예약 실패 시 새로운 전달 경로 없이 기록·종료 유지.
- 마지막 구간의 별도 ID 보존과 이전/주변 ID 정리.
- 정지 후 재개 시 이전 예약 취소, 수동 초기화 시 미래 알림 취소.

단순 API 호출 횟수만 보지 않고 예약·표시 목록과 게시 이력을 가진 테스트 대역으로 검사했다. 물리적 소리·진동 측정을 대신하지 않는다. 전체 정적 분석도 **No issues found**로 통과했다.

[수정 전 검사](artifacts/2026-09-19-single-timer-alert/tests-before.log), [수정 후 검사](artifacts/2026-09-19-single-timer-alert/tests-after.log), [정적 분석](artifacts/2026-09-19-single-timer-alert/analyze.log).

## 종료 조건과 경계

릴리스 APK의 1분 타이머를 화면이 꺼진 상태로 완료해 OS 게시 이력에 종료 알림 한 번만 나타나고, 그 알림이 정리 후에도 남으며, 명시적 초기화로 제거되는지 확인한다. 실제 폰의 소리·진동·장시간 절전·iPhone 설치·사용자 관찰은 별도다. 공부·하루·취침의 첫 버전 기능 확장 중단은 유지한다.

## 릴리스 실행 결과

전용 Android API 34 / ARM64 / 영어 가상기기에서 **360926 → 360927** 업데이트 후 `QA_single_alert` 1분 타이머로 위 종료 조건을 통과했다. 기존 데이터를 삭제하지 않았다.

| 확인 | 결과 |
|---|---|
| 화면 꺼짐 | 종료 후 관측 시 `mWakefulness=Asleep` |
| 종료 알림 게시 | 예정 09:22:22 KST, OS `notification_enqueue`에서 ID 4200 한 번 관측 |
| 별도 완료 게시 | ID 1001은 0회 |
| 종료 후 유지 | ID 4200 유지, 알림 창에 `The time set for QA_single_alert has ended.` 표시 |
| 명시적 초기화 | 앱의 남은 알림 제거 확인 |
| 재실행 후 기록 | 기존 합성 4분 + 이번 1분 = 운동 합계·일별 추이 5분 유지 |
| 충돌 | fatal crash log 비어 있음 |

게시 로그에는 진행 알림 ID 1000의 갱신과 `ranker_group` 요약 ID 2147483647도 있다. 이를 숨기거나 종료 알림으로 합산하지 않았다. 실제 종료 내용의 ID 4200은 1회이며, 이전의 별도 완료 ID 1001은 없다. 물리적 소리·진동 횟수를 측정한 결과는 아니다. 기록 검사는 화면 합계이며 모든 DB 행 ID 대조와 구분한다.

[게시 이벤트](artifacts/2026-09-19-single-timer-alert/timer-enqueue-events.txt), [전체 이벤트 로그](artifacts/2026-09-19-single-timer-alert/events-after-deadline.log), [알림 창](artifacts/2026-09-19-single-timer-alert/notification-shade.png), [재실행 후 통계](artifacts/2026-09-19-single-timer-alert/stats-after-restart.png), [실행 결과](artifacts/2026-09-19-single-timer-alert/android-install-check.json).

## 최신 파일

[Android 확인용 APK 0.9.0 (360927)](../../build/observation/lifeapp-observation-dev-20260919-single-alert.apk), `com.ymcompany.lifeapp.dev`, `lib/main.dart`.

- **75,345,838 bytes (약 72 MiB)**, dev 릴리스 모드, 기존 개발용 인증서 서명. 운영 배포 서명이 아니다.
- SHA-256: `b2fe9ab94009b32c4cb15af85f69f278bdfb69a43406c29a82f739dfc8050bfc`.
- `debuggable=false`, debug kernel 없음, ARM64·ARMv7·x86_64 AOT 라이브러리 확인.
- [파일 식별](artifacts/2026-09-19-single-timer-alert/observation-apk.json), [서명](artifacts/2026-09-19-single-timer-alert/signature.txt), [빌드 로그](artifacts/2026-09-19-single-timer-alert/build.log).

Flutter 3.35.3/JDK 17로 [릴리스 빌드 절차](2026-09-19_release_preview.md)의 버전만 360927로 지정했다. Crashlytics 매핑 업로드는 제외했다. 기존 Amazon Appstore SDK R8 stack-map 경고는 남는다. 검사 후 debug용 플러그인 등록 설정과 전용 가상기기의 정확한 알람 권한을 원래 상태로 복원했다. 이전 APK는 덮어쓰지 않았다.
