# 최근 수정 이후 전체 회귀·iOS 연결 확인

2026-09-19. 메뉴 진입·일정 저장·날짜 선택·알림 처리 등 최근 변경을 포함한 현재 작업 트리를 검사한다. 이번 작업은 새 기능을 추가하는 단계가 아니라 기존 첫 버전들이 함께 작동하는지 확인하는 단계다.

## 전체 자동 검사

`LIFEAPP_FLUTTER_ROOT=/Users/yumin/.cache/life-app-sdks/flutter-3.35.3 tool/flutterw test --no-pub --reporter expanded`로 **511개 통과, 기존 비활성 1개**를 확인했다. 이전 좁은 범위의 검사 수를 합산한 값이 아니다.

비활성 항목은 `test/features/journal/journal_calendar_test.dart`의 `Timeline entry opens detail sheet with buddy comment and suggestions`이다. 기존 `skip: true`와 ‘현재 UI 구조/스크롤 동작에 맞춰 수정 필요’ 주석이 있으며 이번에 활성화하거나 통과로 세지 않았다.

[전체 검사 로그](artifacts/2026-09-19-regression-pass/full-tests.log).

## iOS 검증 범위

이번에 만든 별도 iPhone 16 Pro / iOS 18.6 가상기기 `8FC732EF-BF72-4C67-A1EA-AEA9E8F12A3F`에서 `integration_test/day_sleep_journey_test.dart`를 실행한다. 기존 개인 기기와 다른 QA 기기는 지우거나 변경하지 않는다.

실제 앱 main·컨트롤러·Isar·설정 저장소·오디오 플러그인을 사용한다. 일정 저장, 공부 실행·일시정지, 취침 계획 저장, 미완료 공부가 있을 때 소리 재생 차단, 공부 부분 종료, 소리 재생·정지·재개·닫기, 선택적 아침 자기 보고, 각 기록 보존을 확인하는 짧은 시나리오다. 밤새 실행·실기기 잠금·통화·물리적 소리 품질을 검증하는 것은 아니다.

## iOS 확인 결과

시나리오 **1개 통과**. 영어 환경에서 일정 1건·취침 계획·공부 4초 기록이 그대로 유지됐다. 미완료 공부가 있으면 소리 재생을 막고, 공부를 명시적으로 마친 뒤에는 소리의 정지·재개가 원래 종료 시각을 유지했다. 소리 화면을 닫고 다시 열면 자동 재생하지 않았다. 아침 자기 보고 1건은 잠든 시각만 입력하고 기상 시각·수면 구간은 미확인으로 남겼다.

[iOS 시나리오 로그](artifacts/2026-09-19-regression-pass/ios-journey.log), [진행 중 취침 계획 화면](artifacts/2026-09-19-regression-pass/ios-in-progress.png).

통합 검사 종료 시 시험 앱과 데이터 컨테이너가 정리되어, 로그에 있는 임시 캡처 경로는 남아 있지 않다. 위 진행 중 화면은 별도로 보존했다. 소리·아침 기록의 결과는 시나리오의 상태·저장소 검증 로그에 근거하며 보존한 화면 캡처로 주장하지 않는다.

이후 `lib/main.dart`로 **일반 iOS 가상기기 debug 앱**을 다시 빌드·설치·실행해 초기 안내 화면도 확인했다. [빌드 로그](artifacts/2026-09-19-regression-pass/ios-main-build.log), [빌드 식별](artifacts/2026-09-19-regression-pass/ios-main-build.json), [일반 앱 실행 화면](artifacts/2026-09-19-regression-pass/ios-main-onboarding.png). 실제 iPhone용 서명 앱이나 배포 파일은 아니다.

## 결론과 남은 검증

이번 검사에서 제품 코드 수정이 필요한 실패는 없었다. 전체 검사 시작 전과 종료 후의 [주요 소스 해시](artifacts/2026-09-19-regression-pass/source-check.json)가 동일하다. [검증 요약](artifacts/2026-09-19-regression-pass/verification.json).

Android 확인용 파일은 기존 [APK 360930](2026-09-19_schedule_dates.md)을 유지한다. 파일 해시도 그대로이며 새 APK 번호를 만들지 않았다. 검사 후 이번에 만든 iOS 가상기기는 정리했다.

기존 일지 상세창 비활성 검사 1개, 실제 폰의 잠금·알림·통화·오디오, iPhone 서명·설치, 지인 사용 반응은 남아 있다. 기능 확장 중단과 [하루 흐름 첫 사용 확인](../strategy/2026-09_daily_flow_observation.md)의 관찰 우선순위를 유지한다.

후속: [일지 상세창 검사 복구](2026-09-19_journal_detail_check.md)에서 비활성 검사를 활성화했고, 최종 전체 실행은 **512개 통과·건너뛰기 0개**다. 위 511개·비활성 1개는 이 문서 작성 당시의 결과이며, 실기기·사용자 검증 대기는 그대로다.
