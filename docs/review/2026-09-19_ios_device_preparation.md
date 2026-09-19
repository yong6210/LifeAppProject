# iPhone 설치 준비 점검

2026-09-19. 실기기 연결을 기다리는 동안 현재 일반 앱을 iPhone용으로 빌드해 서명과 컴파일의 상태를 구분했다. 제품 기능이나 개발팀 식별값은 변경하지 않았고, 발견한 개발용 빌드 설정 오류를 수정했다.

## 서명 단계에서 확인된 막힘

로컬에 유효한 Apple Development 인증서 1개가 있지만, Xcode 16.4의 서명 빌드는 다음 오류로 실패했다.

- `No Accounts: Add a new account in Accounts settings.`
- `No profiles for 'com.ymcompany.lifeapp.dev' were found`

확인한 두 로컬 프로비저닝 프로파일 경로에도 프로파일이 없었다. 인증서만으로 설치 준비가 끝난 상태는 아니다. 개발팀 계정 등록·앱과 기기에 맞는 프로파일 준비 후 다시 서명해야 한다. 계정이나 개발팀을 임의로 교체하지 않았다.

[서명 빌드 로그](artifacts/2026-09-19-ios-device-preparation/signed-build.log).

## 재현 명령

```sh
LIFEAPP_FLUTTER_ROOT=/Users/yumin/.cache/life-app-sdks/flutter-3.35.3 \
  tool/flutterw build ios --release --flavor dev --target lib/main.dart \
  --dart-define=FLAVOR=dev --build-name=0.9.0 --build-number=360930 --no-pub
```

컴파일 확인은 같은 명령에 `--no-codesign`을 추가해 별도로 실행했다. 서명이 없는 앱은 설치용 IPA나 배포 준비 완료로 안내하지 않는다.

## 발견한 빌드 오류와 수정 결과

첫 서명 제외 빌드는 네이티브 링크 이후 FlutterFire 단계에서 `FirebaseJsonException`으로 실패했다. `firebase.json`의 iOS 설정에 `Release-dev`가 없었고, 개발용 릴리스도 Crashlytics 심볼 업로드를 호출했다. [수정 전 로그](artifacts/2026-09-19-ios-device-preparation/unsigned-build.log).

- `firebase.json`에 `Profile-dev`·`Release-dev`를 추가했다. 기존 dev 서비스 plist의 앱 ID·프로젝트 ID를 사용하고 `uploadDebugSymbols`는 false로 설정했다. 기존 다른 설정은 보존했다.
- Xcode 심볼 업로드 단계는 기존 Debug 생략을 유지하면서 `*-dev`도 생략한다. 운영·staging의 비 Debug 분기는 유지한다.

수정 후 **ARM64 iPhone용 dev 릴리스 빌드가 통과**했다. 결과는 `0.9.0 (360930)`, `com.ymcompany.lifeapp.dev`, 약 65.2 MB이며 서명·내장 프로파일이 없다. 빌드 출력 `build/ios/iphoneos/Runner.app`은 다음 빌드로 바뀔 수 있으므로 고정 배포 파일로 세지 않는다.

[수정 후 빌드 로그](artifacts/2026-09-19-ios-device-preparation/unsigned-build-fixed.log), [바이너리 확인](artifacts/2026-09-19-ios-device-preparation/verification.json).

실제 업로더 대신 로컬 모의 명령으로 7개 설정의 분기를 검사했다. dev/Debug는 호출하지 않고 운영·staging 비 Debug는 기존 호출을 유지했다. 두 새 설정과 dev plist의 일치, 기존 Firebase 설정 보존도 확인했다. [설정 검사](artifacts/2026-09-19-ios-device-preparation/build-settings-check.json). 프로젝트 plist 문법과 `git diff --check`도 통과했다. Dart 코드 변경이 없어 전체 Flutter 테스트를 중복 실행하지 않았다.

## 다음 실행

[하루 흐름 첫 사용 확인표](../strategy/2026-09_daily_flow_observation.md)의 iPhone 설치 조건을 따른다. 계정 등록과 기기 연결 후 기존 설치·기록 유무 확인, 서명 빌드, 설치, 짧은 타이머의 잠금·복귀·종료 알림 순서로 진행한다. 사용자의 계정 로그인·기기 신뢰 조작은 본인이 직접 한다.

실기기 잠금·알림·오디오 및 참여자 관찰은 미실시다. 기존 Android APK 360930과 전체 자동 검사 512개 통과 기록은 유지한다.
