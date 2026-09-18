# 공부 복귀·완료·다음 실행의 네이티브 통합 검사

2026-09-19. [직접 복귀](2026-09-19_study_resume_entry.md)와 [종료 화면](2026-09-19_study_finish_screen.md)의 후속 검증.

## 목적과 조건

실기기 연결 확인에서 Android는 연결 없음, iPhone/iPad는 unavailable 상태였다. 따라서 실기기 검사를 완료로 바꾸지 않고 새 전용 Android API 34 에뮬레이터와 iOS 18.6 시뮬레이터에서 검사한다. 기존 가상기기/사용자 설치를 초기화하거나 덮어쓰지 않는다.

`integration_test/app_boot_smoke_test.dart`에서 실제 `main()`, Provider, 네이티브 플러그인, Isar, SharedPreferences와 실제 시계를 사용한다. 타이머 서비스 대역·시간 가속은 사용하지 않는다. 과제 `QA example task`와 모든 실행 기록은 합성 시험 자료다. 기본 로컬 빌드 설정이며 로그인/구매나 알림 권한 승인을 진행하지 않는다.

기존 검사에서 새 구성 재사용 버튼을 누른 뒤 기존 실행을 여는 순서를, 상단의 `study-open-existing` 버튼으로 바로 복귀하는 순서로 갱신했다. 완료 화면 뒤 두 번째 실행도 추가했다.

## 확인할 계약

1. 초기 안내 → 홈 → 집중 1분+휴식 1분 준비. 준비만으로는 타이머가 시작되지 않는다.
2. 잠시 실행 후 구성 화면 복귀로 정지. 정지 중 시간이 줄지 않고, 홈의 취침 화면을 거쳐도 기존 공부를 교체하지 않는다.
3. 상단에서 기존 공부로 바로 복귀하고 직접 재개. 집중 경과 60초가 한 건 저장되고 휴식은 자동 시작하지 않는다.
4. ‘이번 휴식 마치기’ 후 완료 화면에 카운트다운/집중 시작 버튼이 없고 첫 기록은 유지된다.
5. 구성 화면에서 최근 구성을 재사용하면 60초의 새 준비 상태다. 자동 시작하지 않으며 미완료 타이머로 오인하지 않는다.
6. 두 번째 실행을 직접 시작하고 5초 이상 지난 뒤 ‘여기서 마치고 기록하기’와 진행 미확인을 선택한다. 별도 실행 ID의 부분 기록이 추가되고 첫 60초 기록은 변하지 않는다. 저장 영수증과 DB의 경과 초가 일치하며 남은 실행이 없다.

## 해석 범위와 다음 단계

검사 실행기는 일반 관찰용 APK와 별도다. 최신 일반 관찰용 파일은 [실행 카드](../strategy/2026-09_lifebuddy_first_observation_runbook.md)의 고정 파일명/해시를 사용한다. 통합 검사로 만들어진 `app-dev-debug.apk`를 참가자용 파일로 전달하지 않는다.

이 검사는 전경 화면 전환·실제 플러그인/저장소 연결의 증거다. 실기기 알림 도착, 잠금, 장시간 백그라운드, 앱 프로세스 재시작, 접근성 읽기, 사용자 이해도·재사용 수요의 증거는 아니다. D1~D4의 실기기 칸과 H1/H2/H3는 미실시를 유지한다. 이번에는 오프라인 차단·백업 복구 모드를 실행하지 않으므로 이전 관련 검사를 새로 통과했다고 주장하지 않는다.

실기기가 연결되면 D1~D4를 해당 파일로 실행하고, 첫 참가자의 최근 실제 문제와 맞는 경우에만 구성 선택 비교를 진행한다. 추가 기능의 선행 개발보다 이 관찰의 막힘을 다음 수정 우선순위로 삼는다. 참여자에게 연락하거나 배포하지 않았다.

## 첫 검사에서 수정한 부분

Android 첫 시도는 첫 60초 기록·휴식 종료·다음 실행 시작까지 진행한 뒤 두 번째 실행의 종료 질문에서 실패했다. 이전 자연 종료 카드와 현재 팝업에 같은 ‘진행 확인 없이 시간 저장’ 문구가 있어 검사 함수가 가려진 배경의 첫 일치 항목을 골랐다. 검사 선택자를 `BottomSheet` 내부로 한정했다. 이는 앱 저장 오류의 재현이 아니며, 첫 실행 실패를 통과로 세지 않는다. [첫 시도 로그](artifacts/2026-09-19-study-journey/android_attempt1/test.log)를 보존했다.

첫 실패 후 Flutter 검사 도구가 시험 앱을 정리했고, 다음 실행 전 앱 패키지가 없음을 확인했다. 기존 사용자 앱을 삭제해서 초기 상태를 만든 것이 아니다. 일반 제품 코드는 이번 검사에서 수정하지 않았다.

## Android 최종 결과

재실행 통과(1개 통합 시나리오). 첫 집중 60초와 두 번째 집중 5초가 서로 다른 실행 ID로 2건 남았다. 새 준비 시 자동 시작 없음, 최종 미완료 실행 없음. 알림 권한은 부여하지 않았고 시작 시 `permissionRequired`였다. 완료 시 `notScheduled`를 실제 전달 성공으로 해석하지 않는다.

[Android 최종 로그](artifacts/2026-09-19-study-journey/android_test.log) · [환경/결과](artifacts/2026-09-19-study-journey/android_run.json)

[기존 공부 복귀](artifacts/2026-09-19-study-journey/android_full_app_study_resume.png) · [첫 실행 완료](artifacts/2026-09-19-study-journey/android_full_app_study_finished.png) · [두 번째 실행 기록](artifacts/2026-09-19-study-journey/android_full_app_study_second_result.png). 세 화면을 직접 읽어 버튼과 결과 표시를 확인했다. 영어·일반 글자 크기·밝은 테마 조건이다.

## iOS 한국어 검사 선택자 보완

iOS 첫 시도는 한국어 홈·타이머 시작·정지/취침 화면 진입까지 진행했다. Flutter 3.35.3의 `WidgetTester.pageBack()`은 영어 tooltip `Back`을 먼저 찾고, 없으면 Cupertino 전용 버튼을 찾는다. 이 앱의 한국어 Material 뒤로가기에는 맞지 않아 검사에서 실패했다. 해당 화면의 실제 `BackButton`을 찾아 누르도록 교정했다. 앱의 뒤로가기 버튼을 새로 만든 변경이 아니다. [첫 시도 로그](artifacts/2026-09-19-study-journey/ios_attempt1/test.log)를 보존했다.

## iOS 최종 결과

재실행 통과(1개 통합 시나리오). 한국어 환경에서도 첫 집중 60초와 두 번째 집중 5초가 서로 다른 ID로 2건 저장됐다. 준비 시 자동 시작 없음, 최종 미완료 실행 없음. 알림 권한은 부여하지 않았다.

[iOS 최종 로그](artifacts/2026-09-19-study-journey/ios_test.log) · [환경/결과](artifacts/2026-09-19-study-journey/ios_run.json)

[기존 공부 복귀](artifacts/2026-09-19-study-journey/ios_full_app_study_resume.png) · [첫 실행 완료](artifacts/2026-09-19-study-journey/ios_full_app_study_finished.png) · [두 번째 실행 기록](artifacts/2026-09-19-study-journey/ios_full_app_study_second_result.png). 세 화면을 직접 읽어 버튼과 결과 표시를 확인했다. 일반 글자 크기·밝은 테마 조건이다.

## 검증 요약

| 항목 | 결과 |
|---|---|
| Android API 34, 영어, 전용 새 설치 | 최종 통합 검사 1 통과 |
| iOS 18.6 iPhone 16 Pro, 한국어, 전용 새 설치 | 최종 통합 검사 1 통과 |
| 처음/다음 기록 분리 | 두 환경 모두 60초 + 5초, 별도 ID, 2건 |
| 정적 분석 | 지적 0 |
| 단위/위젯 전체 | 이번에는 재실행하지 않음. 직전 제품 코드 기준 373 통과·기존 skip 1 |
| 실기기·알림 전달·참가자 관찰 | 미실시 |

[정적 분석 로그](artifacts/2026-09-19-study-journey/analyze.txt). 이번 변경은 통합 검사와 문서이며 제품 소스·기존 일반 관찰용 APK는 유지했다. Android 최종 실행 이후 iOS의 언어 의존 뒤로가기 선택자만 보완했으며 앱 코드는 동일하다. 두 전용 가상기기는 검사가 끝난 뒤 종료했다. 커밋·푸시·배포는 하지 않았다.

재현할 때는 앱이 없는 별도 가상기기를 준비하고 아래 명령의 기기 ID를 지정한다. 실제 사용자 설치에서 실행하지 않는다. 한국어 iOS 환경은 새 가상기기의 언어/지역을 ko/ko_KR로 지정한다.

```sh
LIFEAPP_FLUTTER_ROOT=/Users/yumin/.cache/life-app-sdks/flutter-3.35.3 tool/flutterw test integration_test/app_boot_smoke_test.dart -d <전용-가상기기-ID> --flavor dev --dart-define=FLAVOR=dev --no-pub --reporter expanded
```

일반 `lib/main.dart` 진입점으로 Android dev debug와 iOS simulator 빌드를 다시 생성해 모두 통과했다. 최종 iOS 설정에 QA/VERIFY 플래그가 없고, 고정 관찰 APK의 해시도 기존 값과 일치함을 확인했다. [산출물 확인](artifacts/2026-09-19-study-journey/verification.txt).
