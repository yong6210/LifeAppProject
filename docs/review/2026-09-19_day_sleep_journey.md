# 하루 → 취침 → 아침 전체 흐름 점검

- 날짜: 2026-09-19
- 상태: 연결 시나리오와 진행 방해 오류 2건 수정 완료. Android/iOS 가상기기 검사 통과. 실기기·사용자 관찰은 남음.
- 이전: [아침 수면 자기 보고](2026-09-19_sleep_self_report.md)
- 범위: 실제 앱의 연결된 한 시나리오, 진행을 막는 오류 수정, 실기기·지인용 진행표. 새로운 알람·분석·음원은 추가하지 않는다.

## 발견한 막힘과 수정

새 설치에서 일정 파일이 없으면 `ScheduleStore.loadEntries()`는 상수 빈 목록을 반환한다. `ScheduleController._load()`가 그 목록을 직접 정렬하면서 예외를 내고, 홈/일정 화면은 읽기 실패 상태가 되어 **첫 일정 추가가 비활성화**됐다. 이전 저장소 대역은 수정 가능한 목록을 반환해 이 조건을 놓쳤다.

읽어 온 목록을 복사한 뒤 정렬하도록 고쳤다. 실제 빈 임시 디렉터리의 `ScheduleStore`를 사용해 초기 로딩 → 첫 일정 저장 → 재로딩을 검증하는 회귀 검사를 추가했다. 기존 파일 쓰기 실패·삭제 실패 검사도 유지한다.

Android 첫 시도는 입력창이 없다는 검사 오류로 종료됐다. 화면 전환 대기를 보완한 두 번째 시도에서 오류 화면을 직접 확인해 위 원인을 찾았다. 단순 검사 타이밍 문제로 마무리하지 않았다. 초기 실패 로그와 화면은 최종 통과 근거와 구분한다.

초기 로딩을 고친 다음 실행에서는 일정 편집창의 저장 버튼이 실제 앱 테마의 무한 최소 너비를 `Row`에 전달해 레이아웃 예외를 냈다. 이 버튼에 내용에 맞는 최소 너비를 명시했다. 한국어/영어, 320px, 글자 1.3배, 실제 앱 테마에서 편집창 열기→입력→첫 저장을 검사한다.

기존 공부 통합 검사도 홈 취침 버튼의 이전 목적지인 일반 타이머 대신 현재 취침 계획 화면을 기대하도록 갱신했다. 공부의 남은 시간과 정지 상태 보존이라는 검사 조건은 유지했다.

## 연결된 시나리오

`integration_test/day_sleep_journey_test.dart`에서 실제 `main()`·Provider·플러그인·Isar·SharedPreferences·일정 파일·실제 시계를 사용한다. 공급자 대역이나 시간 가속을 쓰지 않는다. 기존 앱이 없는 전용 dev 가상기기에서만 실행하며 로그인·구매·권한 승인·개인 기록 삭제는 수행하지 않는다.

1. 초기 안내 → 홈 → 일정 화면에서 합성 약속 한 건을 입력하고 홈으로 복귀한다.
2. 공부 1분+휴식 1분을 준비하고 약 3초 실행 후 정지한다. 홈에서 내일의 취침 계획을 저장·다시 열어도 공부가 유지되는지 확인한다.
3. 취침 소리 시작은 미완료 공부 때문에 거부된다. 공부의 남은 시간·과제·정지 상태를 그대로 두고 취침 화면에서 나간다.
4. 기존 공부로 돌아와 일부 실행을 명시적으로 마치고 기록한다. 실제 경과 초가 집중 기록 한 건으로 남고 미완료 실행이 해제되는지 확인한다.
5. 취침 소리 15분을 선택해 실제 재생 → 일시정지 → 원래 종료시각으로 재개 → 화면 닫기 → 재열기를 수행한다. 닫기 후 종료시각이 지워지고 재열어도 자동 재생되지 않는다.
6. 소리 사용만으로는 수면 자기 보고가 생기지 않는다. 아침이라고 가정해 두 시각 미확인을 직접 저장하고, 잠든 시각 한쪽만 수정한다. 일어난 시각과 시간 간격은 미확인으로 유지된다.
7. 저장소를 다시 읽어 일정 1건·취침 계획·공부 기록의 ID와 경과 초가 바뀌지 않았는지 확인한다. 수면 타이머 Session은 생성되지 않는다.

이 검사는 저녁/아침 화면 순서를 전경에서 이어 본 것이다. 실제 밤을 보내거나 다음 날까지 기다린 검사는 아니다. 지난 날짜·자정 경계 계산과 삭제/실패 처리의 세부 동작은 앞선 자동 검사 근거를 함께 사용한다.

## 검증 결과

고정 Flutter 3.35.3을 사용했다.

| 검사 | 결과 |
|---|---|
| [자동/위젯 검사](artifacts/2026-09-19-day-sleep-journey/tests.log) | 77개 통과. 신규 일정 회귀 3개와 기존 하루/취침/공부 홈/번역/오디오 경계 포함 |
| [정적 분석](artifacts/2026-09-19-day-sleep-journey/analyze.log) | No issues found |
| [Android 전체 앱](artifacts/2026-09-19-day-sleep-journey/android.log) | API 34, 영어. 연결 시나리오 통과. 일정 1건·계획·집중 4초 기록 유지, 명시적 자기 보고 1건 |
| [iOS 전체 앱](artifacts/2026-09-19-day-sleep-journey/ios.log) | iOS 18.6, 한국어. 같은 연결 시나리오 통과. 일정 1건·계획·집중 4초 기록 유지, 명시적 자기 보고 1건 |
| 일반 앱 빌드 | [Android](artifacts/2026-09-19-day-sleep-journey/android-build.log)와 [iOS simulator](artifacts/2026-09-19-day-sleep-journey/ios-build.log) 통과. 최종 진입점은 `lib/main.dart` |

[최종 검증 발췌](artifacts/2026-09-19-day-sleep-journey/verification.txt). 변경 형식 검사와 문서 로컬 링크 검사도 통과했다. 전용 가상기기는 확인 후 종료했으며, 실기기 설치·외부 배포·커밋·푸시는 하지 않았다.

Android의 [취침 계획](artifacts/2026-09-19-day-sleep-journey/android-bedtime_plan.png), [소리 재생](artifacts/2026-09-19-day-sleep-journey/android-bedtime_sound.png), [아침 기록](artifacts/2026-09-19-day-sleep-journey/android-morning_report.png) 캡처를 직접 읽어 시각·상태·동작 버튼을 확인했다.

iOS의 [취침 계획](artifacts/2026-09-19-day-sleep-journey/ios-bedtime_plan.png), [소리 재생](artifacts/2026-09-19-day-sleep-journey/ios-bedtime_sound.png), [아침 기록](artifacts/2026-09-19-day-sleep-journey/ios-morning_report.png)도 직접 읽어 한국어 입력 시각·미확인 상태와 버튼을 확인했다.

실패 이력: Android [첫 시도](artifacts/2026-09-19-day-sleep-journey/android-attempt1.log)와 [대기 보완 후](artifacts/2026-09-19-day-sleep-journey/android-attempt2.log), [일정 오류 화면](artifacts/2026-09-19-day-sleep-journey/android-first-schedule-error.png), [버튼 레이아웃 실패](artifacts/2026-09-19-day-sleep-journey/android-attempt3.log). 이후 Android [키보드가 버튼을 가린 검사 실패](artifacts/2026-09-19-day-sleep-journey/android-attempt4.log)는 검사에서 입력 후 키보드를 닫도록 보완했다. iOS의 [수정 전 일정 실패](artifacts/2026-09-19-day-sleep-journey/ios-attempt1.log), [키보드 전환 선택자 실패](artifacts/2026-09-19-day-sleep-journey/ios-attempt2.log)도 최종 통과로 세지 않는다.

기존 `app_boot_smoke_test.dart`의 취침 목적지 기대값은 갱신했지만 이번에 그 60초 자연 종료/다음 실행 시나리오 전체를 재실행하지는 않았다. 이번 네이티브 근거는 새 통합 시나리오와 실제 일부 기록 보존 검사다.

## 일반 Android 확인용 앱

[lifeapp-observation-dev-20260919-day-sleep.apk](../../build/observation/lifeapp-observation-dev-20260919-day-sleep.apk)는 `lib/main.dart`로 별도 빌드한 일반 dev debug 앱이다. 통합 검사 실행기가 아니다. 로컬 기본 설정을 유지하며 외부로 배포하지 않았다.

- 패키지: `com.ymcompany.lifeapp.dev`, 버전 `0.9.0 (360919)`, minSdk 26 / targetSdk 36
- 크기: 240573114바이트
- SHA-256: `ab94e569dca6d59195db2606df6f975756d1e3fb44d603978e61379353f28d10`
- [바이너리 식별](artifacts/2026-09-19-day-sleep-journey/observation-apk.json) · [일반 앱 빌드 로그](artifacts/2026-09-19-day-sleep-journey/android-build.log)

고정한 APK 자체를 전용 Android 가상기기에 설치하고 일반 Activity로 시작해 [초기 안내 화면](artifacts/2026-09-19-day-sleep-journey/android-ordinary-onboarding.png)을 확인했다. 일반 APK의 이 검사는 시작 화면까지이며, 연결 시나리오는 위 별도 통합 검사 실행기의 결과다.

이전 집중 환경 안내 APK에는 새 하루/취침/아침 흐름이 없다. 해당 흐름을 확인할 때는 위 파일과 해시를 사용한다. 개인 기록이 있는 같은 dev 패키지 설치를 덮어쓰지 않는다. iOS 시뮬레이터 검사와 실제 iPhone에 설치 가능한 서명된 앱 준비는 구분한다.

## iPhone 실기기용 컴파일 후속

폰 연결을 기다리는 동안 시뮬레이터와 별도로 **실기기용 서명 전 빌드**를 완료했다. `lib/main.dart`, dev/debug, `0.9.0 (360919)`, Flutter 3.35.3, Xcode 16.4 환경이다. 약 361초의 Xcode 빌드가 통과했고, Mach-O 결과는 `arm64`, 플랫폼 `IOS`, 최소 OS 15.0, SDK 18.5다.

[빌드 로그](artifacts/2026-09-19-day-sleep-journey/iphone-build.log) · [결과물 식별](artifacts/2026-09-19-day-sleep-journey/iphone-build.json) · [실기기 아키텍처 확인](artifacts/2026-09-19-day-sleep-journey/iphone-mach-o.txt) · [연결/서명 사전 확인](artifacts/2026-09-19-day-sleep-journey/iphone-preflight.json)

결과물은 `build/ios/iphoneos/Runner.app`이며 **서명되지 않았고 설치용 IPA가 아니다.** 이 Mac의 개발 인증서는 프로젝트에 설정된 팀과 일치하지만, 일반 프로파일 저장 위치에서 이 dev 앱 또는 와일드카드 프로비저닝 프로파일은 찾지 못했다. 연결 조회 결과 Android 실기기는 없고, 알려진 iPhone/iPad는 오프라인이었다. 기기 연결 후 해당 기기의 설치 가능 여부·서명 프로파일·기존 앱 유무를 확인해야 한다. 이번에는 서명 설정이나 계정, 개인 기록을 변경하지 않았다.

iOS 원본 설정에 백그라운드 `audio` 선언이 있는 것도 확인했다. 이 선언이나 컴파일 성공은 실제 잠금 재생·알림 전달의 증거가 아니다. [Apple의 Xcode 지원 표](https://developer.apple.com/xcode/system-requirements)는 SDK와 Device Support를 별도로 구분하므로, 로컬 SDK가 18.5라는 사실만으로 알려진 iPhone의 iOS 26.3 설치 가능/불가능을 단정하지 않았다. 연결 후 실제 확인이 남는다.

재현 명령:

```sh
LIFEAPP_FLUTTER_ROOT=/Users/yumin/.cache/life-app-sdks/flutter-3.35.3 tool/flutterw build ios --debug --no-codesign --flavor dev --dart-define=FLAVOR=dev --target lib/main.dart --build-name=0.9.0 --build-number=360919 --no-pub
```

이 후속은 빌드 준비 검사다. 위 77개 자동 검사와 두 가상기기 실행은 앞선 연결 점검 결과이며, 이번에 다시 실행한 결과로 세지 않는다. 실제 폰에 설치·실행하거나 사용자 반응을 관찰하지 않았다.

## 실기기·사용자 확인으로 넘길 범위

[약 10분 진행표](../strategy/2026-09_day_sleep_observation.md)에 기기별 전경 확인, 잠금/다른 오디오/프로세스 종료의 별도 확인, 지인용 네 가지 과제와 빈 결과 양식을 정리했다. 발송·모집·실제 관찰은 수행하지 않았다.

이번 통합 점검과 일반 앱 빌드가 통과했으므로 하루·취침의 첫 검증용 기능 추가를 여기서 마친다. 다음 행동은 해당 빌드로 실제 폰의 동작을 확인하고 첫 사용자의 막힘을 기록하는 것이다. 실제 결과가 나오면 가장 큰 막힘 하나를 수정하며, 관찰 대기 중 알람·분석을 계속 추가하지 않는다.
