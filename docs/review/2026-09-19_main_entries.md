# 홈·더 보기의 첫 사용 진입 통일

현재 확인용 앱은 [일정 저장 대기 보호 APK 360929](2026-09-19_schedule_save.md)이다. 아래 360928은 당시 진입 검사 이력이다.

2026-09-19. 새 기능을 추가하지 않고 기본 메뉴가 이미 구현한 첫 버전으로 연결되도록 수정한다. 종료 조건은 더 보기의 집중·운동·수면 및 홈 운동 진입을 실제 일반 앱에서 확인하고 기존 화면 검사를 통과하는 것이다.

## 변경

- 더 보기 ‘집중’: 범용 타이머 대신 홈과 같은 공부 구성 선택 화면. 최근 구성과 기존 실행 복귀도 같은 흐름을 사용한다.
- 더 보기 ‘수면’: 구형 수면 타이머 대신 취침 계획. 아침 자기 보고와 취침 소리 진입도 이 화면에서 제공한다.
- 홈과 더 보기 ‘운동’: 예시 코스 선택 대신 운동 기록 화면. 직접 운동 이름·시간을 정하는 타이머와 실제 수행 기록을 제공한다.
- 홈 운동 버튼과 설명도 한국어·영어에서 실제 도착 화면에 맞춘다.

기존 운동 내비게이터 코드를 삭제하지 않는다. 해당 화면의 기존 실행 보호 통합 검사는 홈 버튼 의존을 제거하고 명시적으로 구형 화면을 열도록 조정했다. 이번 검증에서 이 통합 검사를 다시 실행한 것으로 세지 않는다. 앱 전체의 구형 진입이나 구매 화면을 제거한 작업도 아니다.

## 자동 검사

공부 구성·취침 계획·홈·직접 운동 준비·운동 기록의 기존 검사 **38개 통과**. `flutter analyze --no-pub`는 **No issues found**. 단순 경로 치환을 복제한 새 단위 검사는 추가하지 않고 실제 APK의 메뉴 탐색으로 연결을 확인한다.

[검사 로그](artifacts/2026-09-19-main-entries/tests.log), [정적 분석](artifacts/2026-09-19-main-entries/analyze.log).

공부·하루·취침의 첫 기능 확장 중단은 유지한다. 실제 폰 잠금·알림·오디오, iPhone 서명·설치, 지인 관찰 결과는 여전히 미실시다.

## 일반 앱 확인 결과

전용 Android API 34 / ARM64 / 영어 가상기기에 **360927 → 360928** 업데이트 설치했다. 데이터를 지우지 않았다. 더 보기 집중 → 공부 구성, 운동 → 운동 기록 → 직접 운동 타이머 준비, 수면 → 취침 계획을 확인했다. 홈의 ‘Workout records & timer’도 같은 운동 기록 화면을 열었다. 뒤로 가기로 원래 메뉴에 복귀했으며 새 타이머를 시작하거나 기록을 저장하지 않았다. 충돌 로그는 비어 있다.

[화면 확인 결과](artifacts/2026-09-19-main-entries/android-entry-check.json), [공부](artifacts/2026-09-19-main-entries/more-study.png), [운동](artifacts/2026-09-19-main-entries/more-workout.png), [취침](artifacts/2026-09-19-main-entries/more-bedtime.png), [홈 운동](artifacts/2026-09-19-main-entries/home-workout.png). 화면 캡처와 UI 계층을 함께 확인했다. 이번 진입 정리의 종료 조건을 충족했다. 실제 폰·iOS 재실행 검증 결과로 세지 않는다.

## 최신 파일

[Android 확인용 APK 0.9.0 (360928)](../../build/observation/lifeapp-observation-dev-20260919-main-entries.apk), `com.ymcompany.lifeapp.dev`, 실제 `lib/main.dart` 진입.

- 75,345,846 bytes (약 72 MiB), dev 릴리스 모드, 기존 개발용 인증서 서명. 운영 배포 서명이 아니다.
- SHA-256: `458d9e34dd8e8b913a85a423963f2b1f2b0915348bad22038650eb132dca1204`.
- `debuggable=false`, debug kernel 없음, ARM64·ARMv7·x86_64 AOT 확인.
- [파일 식별](artifacts/2026-09-19-main-entries/observation-apk.json), [빌드 로그](artifacts/2026-09-19-main-entries/build.log), [서명](artifacts/2026-09-19-main-entries/signature.txt).

Flutter 3.35.3/JDK 17로 기존 릴리스 절차를 사용했다. Crashlytics 매핑 업로드는 제외했다. 기존 Amazon Appstore SDK R8 경고는 남으며, 빌드는 성공했다. 검사 후 debug용 플러그인 등록 설정을 복원했다. 이전 APK 파일은 보존했다.
