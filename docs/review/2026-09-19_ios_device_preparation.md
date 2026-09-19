# iPhone 설치 준비 점검

2026-09-19. 실기기 연결을 기다리는 동안 현재 일반 앱을 iPhone용으로 빌드해 서명과 컴파일의 상태를 구분했다. 제품 기능이나 개발팀 식별값은 변경하지 않았고, 발견한 개발용 빌드 설정 오류를 수정했다.

**현재 결과:** Xcode 26.6(17F113) 설치·첫 실행·기본 명령행 도구 전환·Xcode 내부 Apple 계정 로그인을 완료했다. iOS 26.5 런타임을 정상 인식하며, 새 도구의 ARM64 dev 릴리스 빌드도 통과했다. 후속으로 iPhone 17 연결·개발자 모드·개발 서명·설치까지 완료했다. 사용자의 개발자 신뢰 설정 후 실제 기기 실행과 앱 프로세스 유지를 확인했다. 화면·잠금·알림 검증은 남아 있다. 아래 초기 실패와 대기는 진행 이력이다.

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

후속 GUI 점검에서 추가 환경 문제를 확인했다. macOS `26.2 (25C5048a)`에서 설치된 Xcode `16.4 (16F6)`를 열면 Launch Services가 `kLSIncompatibleApplicationVersionErr (-10664)`를 반환한다. 앞서 `open` 명령이 성공한 것만으로 실제 Xcode 화면이 열렸다고 판단한 안내는 정정한다. 명령행 빌드 통과와 GUI 실행 성공은 별개다.

[Apple 지원표](https://developer.apple.com/xcode/system-requirements)에 따르면 Xcode 16.4의 지원 범위는 macOS 15.3~26.1.x다. 확인 시점의 Xcode 26.6은 macOS 26.2~26.x를 지원한다. 새 버전 설치 후 프로젝트 빌드·동작은 다시 확인해야 한다.

업데이트 전 상태: 여유 공간 약 3 GiB, 이 프로젝트의 Xcode DerivedData 약 20 GiB. iPhone/iPad 연결은 unavailable이다.

사용자가 캐시 정리와 Xcode 업데이트 진행에 동의한 뒤, `info.plist`의 WorkspacePath가 이 프로젝트를 가리키는 것을 확인하고 해당 DerivedData만 제거했다. 정리 완료 시 여유 공간은 약 23.78 GiB다. 기존 Xcode와 Android 관찰용 APK는 보존했고 APK 해시도 일치한다. [정리 기록](artifacts/2026-09-19-ios-device-preparation/xcode-update-preparation.json).

Apple 공식 다운로드 페이지에서 사용자 로그인을 확인하고 Xcode 26.6 Apple silicon.xip(2.16 GB)의 다운로드를 요청했다. 다만 내장 브라우저에서 링크 클릭과 다운로드 API 호출 뒤에도 로컬 설치 파일을 확인하지 못했다. 사용자가 공식 페이지에서 파일을 다운로드 폴더에 저장하는 단계를 요청해 둔 상태이며 설치 완료로 세지 않는다. 새 Xcode의 실행·프로젝트 빌드 확인 전까지 기존 Xcode는 유지한다.

후속 설치: 사용자가 다운로드 폴더에 저장한 XIP(2,318,258,791바이트)의 Apple Software 서명과 SHA-256을 확인했다. 압축 해제 후 앱의 `codesign --verify --deep --strict`와 Gatekeeper 검사를 통과해 `/Applications/Xcode-26.6.app`에 나란히 설치했다. 버전은 `26.6 (17F113)`이며 기존 `/Applications/Xcode.app`은 보존했다. 사용자 조작 후 첫 실행의 시스템 구성 요소 설치가 완료됐고, 환영 화면과 이 프로젝트의 워크스페이스가 실제로 열리는 것을 확인했다.

새 도구로 실행한 첫 릴리스 빌드는 iOS 26.5 플랫폼 다운로드가 아직 완료되지 않아 generic iOS destination을 찾지 못하고 중단됐다. 컴파일 통과로 세지 않으며 [시도 로그](artifacts/2026-09-19-ios-device-preparation/xcode-26.6-build.log)를 보존했다. 플랫폼 설치 후 재실행한다. Xcode 내부 Apple 계정은 별도 로그인 중이며 시스템 기본 `xcode-select`는 아직 기존 도구를 가리킨다.

## Xcode 업데이트 최종 검증

플랫폼 설치 도중 중복 런타임 한 건이 생겼다. 사용 불가 중복 ID만 제거하고 다운로드 자산은 유지했다. 이후 정상 항목이 Ready로 표시되지만 실제 마운트 경로가 없어 이미지 컴파일에서 새 런타임을 인식하지 못했다. 부팅 중인 iOS 26.5 기기가 없는 것을 확인한 뒤 해당 새 런타임만 연결 해제·재탐색해 복구했다. 기존 iOS 18.6·watchOS 11.5 기기와 기록은 삭제하지 않았다. [설치 로그](artifacts/2026-09-19-ios-device-preparation/ios-platform-install.log), [마운트 복구 전 빌드 실패](artifacts/2026-09-19-ios-device-preparation/xcode-26.6-build-ready.log).

Xcode 설정의 Command Line Tools를 새 버전으로 전환했고, CLI에서도 `/Applications/Xcode-26.6.app/Contents/Developer`와 `26.6 (17F113)`을 확인했다. 사용자 로그인이 끝나 Apple 계정과 Personal Team이 표시되며, 프로젝트 화면은 `dev` / `Any iOS Device (arm64)`로 맞췄다.

최종 빌드 **통과**(521.8초, 약 65.4 MB). 실제 앱 정보는 `com.ymcompany.lifeapp.dev`, `0.9.0 (360930)`, ARM64, Xcode 26.6, iPhoneOS SDK 빌드 `23F81a`다. 앱 서명·내장 프로파일은 없으며 새 도구에서의 실기기 실행이나 가상기기 기능 검사를 통과한 것으로 세지 않는다. [최종 빌드 로그](artifacts/2026-09-19-ios-device-preparation/xcode-26.6-build-remounted.log), [결과 파일 검증](artifacts/2026-09-19-ios-device-preparation/xcode-26.6-build-verification.json).

공간 확보를 위해 기존 시뮬레이터 컴파일 출력과 Android 중간 빌드 캐시도 제거했다. 설치 후 Apple 서명이 검증된 원본 XIP는 정리했다. 설치된 새·구 Xcode, 실제 앱 출력, 고정 Android APK는 유지한다. 마지막 확인의 여유 공간은 약 2.21 GiB다. 제품 코드 추가 변경이나 전체 Flutter 테스트 재실행은 없었다. 최종 연결 조회에서도 실제 iPhone/iPad는 unavailable이었다.

[하루 흐름 첫 사용 확인표](../strategy/2026-09_daily_flow_observation.md)의 iPhone 설치 조건을 따른다. 호환 Xcode 준비, 계정 등록과 기기 연결 후 기존 설치·기록 유무 확인, 서명 빌드, 설치, 짧은 타이머의 잠금·복귀·종료 알림 순서로 진행한다. 사용자의 계정 로그인·기기 신뢰 조작은 본인이 직접 한다.

실기기 잠금·알림·오디오 및 참여자 관찰은 미실시다. 기존 Android APK 360930과 전체 자동 검사 512개 통과 기록은 유지한다.

## 실제 iPhone 설치

2026-09-19 iPhone 17(iOS 26.6.1)의 페어링과 개발자 모드 활성화를 확인했다. 설치 전 lifeapp 번들 ID에 해당하는 앱은 없었다. 일반 Flutter 서명 빌드는 등록 기기 없음으로 실패했으나, 연결 기기를 destination으로 지정하고 `-allowProvisioningUpdates -allowProvisioningDeviceRegistration`을 적용한 Xcode 빌드는 통과했다. 기존 개발팀과 번들 ID를 유지했다.

`build/ios/Release-dev-iphoneos/Runner.app`은 0.9.0(360930)이며 codesign 심층 검사를 통과했다. 프로파일에 대상 기기가 포함됐고 만료 시각은 2026-09-26 03:37:53 UTC다. devicectl 설치는 성공했으나 첫 실행은 Security 오류(서명·권한 또는 사용자 프로파일 신뢰 필요)로 거부됐다. 기기에서 개발자 신뢰를 확인한 뒤 실행을 재시도해야 한다. 화면·잠금·알림 동작은 아직 검사하지 않았다.

빌드 후 디스크 공간 부족이 발생해 실행 중인 빌드가 없고 해당 워크스페이스의 캐시임을 확인한 후 DerivedData의 Build/Intermediates.noindex만 정리했다. 서명된 앱과 기기 데이터는 유지했다.

[서명 빌드 로그](artifacts/2026-09-19-ios-device-preparation/xcode-26.6-device-signed-build.log), [설치 결과](artifacts/2026-09-19-ios-device-preparation/physical-device-install.json).

후속 확인(2026-09-19 12:53 KST): 사용자가 개발자 신뢰 설정을 완료한 뒤 devicectl 앱 실행이 성공했고, 후속 프로세스 조회에서도 Runner 실행을 확인했다. 설치와 실행 단계는 완료했다. 앱 화면 표시와 잠금·알림·오디오 동작은 아직 검증하지 않았다.

사용자가 실제 iPhone에서 앱 화면이 보인다고 확인했다. 다음 검사는 2분·휴식 없는 공부 타이머의 잠금 중 종료 알림과 복귀 상태이며, 아직 결과를 받지 않았다.
