# N3b 전체 앱 진입과 네이티브 실행 검사

- 일자: 2026-09-19
- 범위: N3a 후속. `main()`부터 초기 안내·홈·공부 실행까지 확인.
- 상태: 첫 실행 오류 복구·가상 기기 재검사. 실기기·고객 검증과 N3 전체 완료를 뜻하지 않는다.

## 이번에 발견한 문제

### 초기 안내 뒤 홈 본문이 사라짐

`IOSTabBar`의 `Center`가 하단 탭바에 주어진 세로 공간 전체를 차지했다.
390×844 화면의 회귀 검사에서 본문 높이는 0이었다. `heightFactor: 1`로
내용 높이에 맞게 줄여 홈 본문과 버튼을 사용할 수 있게 했다. 본문 크기와
본문/탭 버튼 조작을 함께 검사한다. [수정 전 가상 화면](artifacts/2026-09-19-full-app/android_home_before_fix.png).

이 문제는 N3a의 개별 화면 연결 검사에서 앱의 실제 탭 구조를 사용하지 않아
잡히지 않았다. 기존 `MaterialApp` 존재 여부만 보는 시작 검사도 통과했다.
따라서 개별 화면 테스트와 앱 전체 진입 검사를 별도 유지한다.

### iOS에서 알림 초기화 결과를 잘못 해석해 앱 진입 중단

iOS 전체 앱 검사에서 `NotificationService.init()` 이후 화면을 띄우지 못했다.
실제 플러그인 17.2.4의 Darwin 구현은 권한 요청 옵션을 모두 끄면 `false`를
반환하지만, 알림 핸들러 초기화는 수행한다. 앱이 이 값을 초기화 실패로
해석해 예외를 던졌다. 시작 영역의 오류 처리 때문에 기다리던 진입도 끝나지
않았다. Darwin의 이 반환값은 정상 초기화로 처리하고 실제 예약 권한은
기존 별도 검사에서 판단한다. Android 초기화 실패와 null 응답은 계속 실패로
처리한다. iOS 테스트 대역도 실제의 false 반환으로 교정했다.

### Android 14에서 타이머 시작 시 프로세스 종료

실제 네이티브 서비스를 연결한 API 34 에뮬레이터에서 다음 오류를 재현했다.

`ForegroundService.registerBroadcastReceiver: One of RECEIVER_EXPORTED or RECEIVER_NOT_EXPORTED should be specified`

사용 중인 `flutter_foreground_task` 3.10.0의 내부 수신기에 API 33+ 비공개
등록 플래그를 적용하고, 콜백 Intent의 수신 범위를 앱 패키지로 제한했다.
[Android 공식 요구사항](https://developer.android.com/about/versions/14/behavior-changes-14#runtime-receivers-exported)을 따랐다.
프로젝트 안에 라이선스를 보존한 해당 버전의 소스를 두고 경로 override로
재현 가능하게 연결했다. 전역 패키지 캐시는 수정하지 않았다.
[Dart/iOS 변경 범위와 유지보수 계획](../../packages/flutter_foreground_task/LIFE_APP_PATCH.md).

이 패치는 기존 API를 유지하는 좁은 호환성 복구다. 최신 Android의 장시간
백그라운드 제한·재부팅·절전·실제 전달을 모두 해결했다는 뜻은 아니다.
공개 전 유지보수되는 플러그인으로의 이행 검토와 기기 매트릭스가 남는다.

### 개발 flavor에서 홈 위젯 갱신 비활성화

위젯 클래스의 실제 패키지는 `com.ymcompany.lifeapp`인데 플러그인이 앱 ID의
`.dev`를 붙여 조회하면서 `ClassNotFoundException`이 발생했다. 완전한 클래스
이름을 `qualifiedAndroidName`으로 전달한다. 홈 화면에 위젯을 직접 배치해
확인한 것은 아니며, 네이티브 갱신 호출의 클래스 조회 오류를 복구한 것이다.

### 느린 초기 설정 저장 중 상태 객체 해제

초기 안내 완료 시 `SettingsMutationController`가 화면에서 구독되지 않은 채
자동 해제되어, 네이티브 저장 뒤 상태 갱신에서 `Future already completed`가
발생했다. 지연 저장소를 쓰는 회귀 검사에서도 같은 오류를 재현했다. 저장이
끝날 때까지 상태 객체를 유지하고, 실패는 호출자에게 원래 오류로 전달한다.
초기 안내 완료 버튼은 저장 중 중복 실행을 막고 실패 시 화면을 유지하며
재시도 메시지를 표시한다. 정상 저장·실패 전달·중복 탭/실패 UI를 검사한다.

## 검사 방법과 제한

`integration_test/app_boot_smoke_test.dart`를 초기 안내 완료 → 홈 진입 → 공부
구성 → 실제 시작 → 잠시 정지/화면 복귀 → 다시 열기/재개 → 자연 종료 → 단일
60초 기록 → 휴식 마침으로 확장했다. `main()`, 실제 Provider, 플러그인, DB,
설정 저장소와 실제 시계를 사용한다. N3a와 달리 타이머 OS 브리지 대역이나
시간 가속을 사용하지 않는다. 플랫폼 권한을 테스트에서 자동 승인하지 않는다.

별도 개발용 가상 기기에서 실행하며 기존 기록이 있는 경우 진행하지 않는다.
정상 검사 종료 후 Flutter 도구가 시험용 앱을 정리한다. 강제 종료된 검사에서
남은 시험 상태와 재설치 상태를 구분해야 한다. 이번 자료의 과제와 기록은
합성 시험 자료이고 실제 참가자의 공부나 제품 선호 증거가 아니다.

| 검사 | 결과 |
|---|---|
| 탭바 회귀 | 수정 전 본문 0으로 실패, 수정 후 통과 |
| 전체 단위/위젯 검사 | 272 통과 / 실패 0 / 기존 skip 1 |
| 정적 분석 | 지적 0 |
| Android API 34 전체 진입·실시간 실행 | 1 통과; 알림 권한 필요 상태에서 60초 단일 기록 |
| iOS 18.6 전체 진입·실시간 실행 | 1 통과; 알림 권한 필요 상태에서 60초 단일 기록 |
| 일반 Android dev debug APK | 빌드 통과 |
| 일반 iOS dev debug simulator | 빌드 통과 |

주요 로그는 `/tmp/life-n3b-android.log`, `/tmp/life-n3b-ios.log`,
`/tmp/life-n3b-tests.log`, `/tmp/life-n3b-analyze.log`에 둔다. 일반 빌드 로그는
`/tmp/life-n3b-android-build.log`, `/tmp/life-n3b-ios-build.log`다. 임시 부팅 추적
출력은 제거했고 `lib/main.dart`의 최종 변경은 없다. 일반 빌드는 테스트
진입점이 아닌 원래 `main()`으로 생성했다. 서명된 공개 배포본은 아니다.

## 가상 기기 화면

Android API 34 Pixel 7은 영어·동적 색상, iOS 18.6 iPhone 16 Pro는 한국어·밝은
테마로 실행했다. DEBUG 배너가 있는 합성 과제/기록이며 공개 배포 화면이 아니다.
결과 캡처는 기록 카드가 표시될 때까지 기다린 뒤 저장한다. 결과 확인 후 위쪽
휴식 버튼으로 돌아가는 검사 스크롤도 보완했다.

- [Android 초기 안내](artifacts/2026-09-19-full-app/android_full_app_onboarding.png) · [홈](artifacts/2026-09-19-full-app/android_full_app_home.png) · [실제 60초 결과](artifacts/2026-09-19-full-app/android_full_app_study_result.png)
- [iOS 초기 안내](artifacts/2026-09-19-full-app/ios_full_app_onboarding.png) · [홈](artifacts/2026-09-19-full-app/ios_full_app_home.png) · [실제 60초 결과](artifacts/2026-09-19-full-app/ios_full_app_study_result.png)

## 남은 문제와 다음 순서

- 개발 설정의 RevenueCat 상품 미설정과 Firestore 원격 설정 권한 오류가
  관찰됐다. 원격 권한을 넓히거나 상품을 생성하지 않았다. 로컬 공부 경로의
  통과 여부와 유료/원격 기능의 출시 가능 여부는 별개다.
- 실제 Android/iOS의 알림 도착, 화면 잠금·백그라운드, OS 프로세스 종료 뒤
  재실행, 어두운 테마·VoiceOver/TalkBack은 아직 완료하지 않았다.
- 홈의 기존 ‘가장 성공 확률이 높은 루틴’ 문구와 자동 계산한 하루 목표는
  실제 성공확률 모델이나 사용자 목표 합의를 뜻하지 않는다. 다음 문구/진입
  정리에서는 현재 구현 수준에 맞게 고치고, 관찰 과제의 공부 구성 진입과
  기존 큰 ‘오늘 루틴 시작’ 버튼이 혼동되는지 확인한다.
- 실제 참가자의 선택 부담·재사용 관찰은 미실시다. 기능 확대보다 기기
  신뢰성과 관찰 중 발견된 막힘을 먼저 해결한다.

커밋·배포·외부 연락은 하지 않았다.

## 재현

Flutter 3.35.3 / Dart 3.9.2 / JDK 17, Xcode 16.4를 사용했다. `tool/flutterw`에
해당 SDK를 `LIFEAPP_FLUTTER_ROOT`로 전달한다. 전체 앱 검사는 기존 자료가 없는
별도 dev 가상 기기에서만 실행한다. 임의로 사용자 앱 데이터를 초기화하지 않는다.

```sh
tool/flutterw test --no-pub
tool/flutterw analyze --no-pub
tool/flutterw test integration_test/app_boot_smoke_test.dart -d <가상기기-ID> --flavor dev --dart-define=FLAVOR=dev --no-pub --reporter expanded
tool/flutterw build apk --debug --no-pub --flavor dev --dart-define=FLAVOR=dev
tool/flutterw build ios --debug --simulator --no-codesign --no-pub --flavor dev --dart-define=FLAVOR=dev
```
