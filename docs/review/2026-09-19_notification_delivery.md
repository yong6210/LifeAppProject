# 완료 알림이 즉시 취소되는 오류 수정

후속 [종료 알림 전달 경로 통합 360927](2026-09-19_single_timer_alert.md)에서 OS 예약 알림을 보존하고 별도 즉시 알림을 제거했다. 최신 사용 확인은 후속 APK로 진행한다. 아래 360926은 당시 검사 이력이다.

2026-09-19. 최신 확인용 앱의 화면 꺼짐 중 타이머 종료 알림과 권한 거부 동작을 검사한다. 실제 Android 폰은 연결되지 않았고 iPhone/iPad는 오프라인이어서 전용 Android API 34 / ARM64 가상기기를 사용했다. 실기기·사용자 관찰 결과로 세지 않는다.

## 발견한 문제

360924에서 기존 합성 기록을 보존한 채 `QA_screen_off`라는 1분 운동 타이머를 시작했다. 정확한 알람 권한 거부 상태에서는 설정 안내와 시작 차단을 확인했고, 권한 허용 후 OS 예약을 확인했다. 화면을 끄고 종료 시각을 지났으나 앱의 완료 알림이 남지 않았다.

- 예약 종료 시각: `2026-09-18 23:56:58 UTC` / 한국 시각 9월 19일 08:56:58.
- 화면 끈 뒤 `mWakefulness=Dozing`, 종료 전·후에는 `Asleep` 상태를 확인했다.
- 종료 시점 로그에 예약 ID 4200 및 완료 ID 1001의 취소가 나타나고, 종료 후 Notification Manager와 알림 창에 앱 완료 알림이 없었다.
- 근거: [OS 예약](artifacts/2026-09-19-notification-delivery/alarms-running.txt), [종료 후 알림 상태](artifacts/2026-09-19-notification-delivery/notifications-after-deadline.txt), [런타임 로그](artifacts/2026-09-19-notification-delivery/runtime.log), [알림 창](artifacts/2026-09-19-notification-delivery/before-fix-shade.png).

`TimerController._completeCurrentSegment`가 완료 알림을 보낸 뒤 `_reset`을 호출했다. `_reset`의 알림 정리는 완료 알림 ID 1001까지 취소하므로 방금 보낸 알림도 사라졌다. 예약 API 성공만 확인한 검사로는 찾지 못한 문제다.

## 변경과 종료 조건

타이머 기록 저장·실행 정리·저장된 실행 상태 제거를 마친 **뒤에 완료 알림을 표시**하도록 순서만 옮긴다. 완료한 모드를 보관해 알림에 전달한다. 사용자 초기화의 기존 알림 취소와 알림 실패 시 실행 종료 처리는 유지한다. 새 기상 알람이나 공부 기능을 추가하지 않는다.

첫 수정 빌드 360925에서 실제 완료 알림이 남는 것을 확인하면서 본문에 내부 모드명 `custom_routine`이 표시되는 것도 발견했다. 최종 코드에서는 기존 번역의 ‘커스텀’ / ‘Custom’ 표시로 연결한다. 타이머 완료를 실제 운동 수행 완료로 새로 해석하지 않는다.

종료 조건은 같은 1분 운동을 화면이 꺼진 상태로 완료했을 때 완료 알림이 남고, 권한 거부 안내가 일치하며, 기존 자동 검사가 통과하는 것이다. 물리적 소리·진동, 밤새 절전, 통화·이어폰, 제조사별 정책은 이번 판정에 포함하지 않는다.

## 자동 검사

회귀 검사 3개: 공부/운동 자연 종료 후 알림이 남는지, 명시적 초기화로 제거되는지, 알림 전달 실패에도 기록·실행 종료가 유지되는지 확인한다. 단순 호출 여부 대신 표시/취소에 따라 변하는 알림 상태를 검사한다.

- 수정 전: 알림 유지 검사 2개 실패, 전달 실패 처리 검사 1개 통과. [로그](artifacts/2026-09-19-notification-delivery/tests-before.log).
- 수정 후: `test/timer` 전체와 Android/iOS 알림 서비스·상태 카드 검사 **75개 통과**. 문구 수정 후에도 다시 실행해 같은 75개 통과. [최종 로그](artifacts/2026-09-19-notification-delivery/tests-final.log).
- 전체 정적 분석: **No issues found**. [최종 로그](artifacts/2026-09-19-notification-delivery/analyze-final.log).

기존 전체 테스트 결과를 이번 실행 수에 합치지 않는다.

## 권한·전달 비교

360925에서 아래 권한 경로와 전달을 확인했다. 권한 판정 코드는 변경하지 않았다.

| 조건 | 결과 |
|---|---|
| OS 알림 권한 대화에서 거부 | 필요 안내 표시, `01:00`·Start 상태 유지, 실행하지 않음 |
| 알림 허용 / 정확한 알람 거부 | 설정 안내의 Later를 선택하면 준비 상태 유지, 예약 성공 표시 없음 |
| 모두 허용하고 화면 끄기 | 예정 시각 09:04:54에 예약 알림 ID 4200 관측 |
| 타이머 정리 후 | 완료 알림 ID 1001이 유지되고 진행 알림 1000·예약 알림 4200은 남지 않음 |
| 알림 창 열기 | Timer complete가 실제 표시됨. 이 중간 빌드에는 내부 모드명 문구가 남아 최종 빌드에서 정정 |

근거: [알림 거부](artifacts/2026-09-19-notification-delivery/fixed-notification-denied.png), [정확한 알람 거부](artifacts/2026-09-19-notification-delivery/fixed-exact-denied-dialog.xml), [정리 후 OS 상태](artifacts/2026-09-19-notification-delivery/fixed-notifications-after-deadline.txt), [중간 빌드 알림 창](artifacts/2026-09-19-notification-delivery/fixed-before-label-shade.png).

예약 알림과 앱 완료 알림을 서로 다른 시점에 관측했다. ‘정리 후 한 개가 남음’은 소리·진동이 전체 과정에서 정확히 한 번 발생한다는 증거가 아니다. 중복 울림 여부는 실제 폰에서 별도 확인한다. 이번에는 실제 오디오를 측정하지 않았다.

## 최종 APK 검사

최종 **360926**을 같은 가상기기에 업데이트하고 `QA_final_alert` 1분 타이머를 다시 실행했다. 화면을 끈 채 예정 시각 **09:10:14 KST**를 지나 **09:10:44에도 Asleep 상태**로 완료 알림 ID 1001이 남아 있었다. 이후 화면을 켜 알림 창의 **Timer complete / Custom routine is finished.**를 확인했다. 실행 정리 후 진행 알림·예약 알림은 남지 않았다.

앱 강제 종료·재실행 후 운동 합계와 일별 추이는 **4분**이었다. 앞선 QA 기록 1분 + 이번 재현 1분 + 수정 빌드 2회 각 1분이며, 미완료 실행으로 복귀하지 않았다. DB의 모든 행 ID를 대조한 검사와 구분한다. fatal crash log는 비어 있다.

[최종 알림 창](artifacts/2026-09-19-notification-delivery/final-shade.png), [화면 꺼짐 중 OS 알림](artifacts/2026-09-19-notification-delivery/final-notifications-after-deadline.txt), [재실행 후 통계](artifacts/2026-09-19-notification-delivery/final-stats-after-restart.png), [실행 결과](artifacts/2026-09-19-notification-delivery/android-install-check.json).

## 사용할 파일

[Android 확인용 APK 0.9.0 (360926)](../../build/observation/lifeapp-observation-dev-20260919-alerts.apk), `com.ymcompany.lifeapp.dev`, `lib/main.dart`.

- **75,345,834 bytes (약 72 MiB)**, dev 릴리스 모드, 기존 개발용 인증서 서명. 운영 배포 서명이 아니다.
- SHA-256: `eda474721b54a9818a9d00c59d5f3aecd81b922a0b3c6779befe3efe24fa547a`.
- `debuggable=false`, debug kernel 없음, ARM64·ARMv7·x86_64 AOT 라이브러리 확인.
- [파일 식별](artifacts/2026-09-19-notification-delivery/observation-apk.json), [서명](artifacts/2026-09-19-notification-delivery/signature.txt), [최종 빌드 로그](artifacts/2026-09-19-notification-delivery/build-final.log).

Flutter 3.35.3/JDK 17, [릴리스 빌드 절차](2026-09-19_release_preview.md)의 버전 번호를 360926으로 지정했다. Crashlytics 매핑 업로드는 제외했고 빌드 성공 후 debug 플러그인 등록 설정을 복원했다. 기존 Amazon Appstore SDK R8 stack-map 경고는 남는다. 이전 APK들은 덮어쓰지 않았다.

## 남은 검증

실제 폰의 잠금·소리·진동·절전·알림 중복 여부, iPhone 설치·서명과 사용자 관찰은 남아 있다. 이번 결과를 야간 기상 알람의 신뢰성이나 출시 준비 완료로 해석하지 않는다. 각 영역의 첫 버전 기능 확장 중단은 유지한다.
