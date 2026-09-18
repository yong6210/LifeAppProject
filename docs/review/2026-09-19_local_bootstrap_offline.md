# 로컬 시작 조건과 네트워크 차단 검사

- 날짜: 2026-09-19
- 선행: [계정·동기화 경계](2026-09-19_local_account_boundaries.md)
- 목적: 수익 전 기본 빌드의 불필요한 원격 초기화를 줄이고 인터넷 없이 핵심 흐름이 동작하는지 확인한다.

후속: 아래 결과는 백업 생성까지의 당시 검사다. [로컬 복구 점검](2026-09-19_safe_local_restore.md)에 실제 복구와 iOS 실행 결과, 기기 간 복구 제한을 별도로 기록한다.

## 구현

`OnlineServicesPolicy.requiresFirebase`는 accounts, remoteConfig, telemetry 중 하나가 켜졌을 때만 true다. purchases만 켜는 경우 Firebase가 필요하다고 간주하지 않는다. 계정 없이 켠 sync/buddyRewards/community도 초기화를 유발하지 않는다.

`FirebaseInitializer.ensureInitialized()`는 로컬 기본값에서 SDK와 설정 파일에 접근하기 전에 반환한다. 이때 SDK 세션이나 초기화 가능 여부를 지우지 않는다. 필요한 기능을 명시적으로 켜면 기존 초기화 경로를 사용한다. 계정·동기화 provider도 자신이 사용하는 정책을 초기화 함수에 전달한다.

`LIFEAPP_TELEMETRY`는 기본 false다. AnalyticsService는 이 조건이 꺼져 있으면 초기화·수집 동의 적용·이벤트·사용자 ID·오류 전송을 수행하지 않는다. 이전 동의 값이 true여도 앱의 전송 경로를 열지 않는다. 빌드 설정과 동의를 구분하며 기존 `LIFEAPP_TELEMETRY_DEFAULT`를 동의 대용으로 사용하지 않는다. 사용할 수 없는 동안 이벤트를 무한히 쌓거나 나중에 재전송하지 않는다. 원격 오류 보고 자체가 실패하면 새 미처리 예외로 이어지지 않도록 처리한다. 기본 모드에서는 기존 Flutter 오류 처리기를 바꾸지 않는다.

네이티브 설정:

- Android: 병합 manifest에서 `FirebaseInitProvider`를 제거했다. 필요 시 Dart의 명시적 초기화 경로를 사용한다.
- Android/iOS/macOS: Analytics 수집을 해당 빌드에서 deactivated로 설정했다. 기존 Analytics 수집 허용 캐시보다 강한 빌드 제한이다.
- Android/iOS/macOS: Crashlytics의 자동 수집 기본값을 false로 설정했다.
- iOS/macOS FlutterFire Core는 네이티브 플러그인 등록 중 번들 plist로 Firebase를 구성한다. Crashlytics 플러그인도 등록 과정에서 네이티브 인스턴스에 접근한다. 이번에 이 등록 구조를 제거하거나 생성된 플러그인 파일을 수정하지 않았다.

따라서 `LIFEAPP_TELEMETRY=true`만으로 Analytics가 재활성화되지 않는다. 해당 빌드의 네이티브 deactivated 설정, 사용자 동의 흐름, 캐시/이전 설치 처리, 지원 기기 검증을 함께 다뤄야 한다. Crashlytics의 이전 런타임 허용 값은 기본 manifest/plist 설정보다 우선할 수 있으므로 기존 설치 업그레이드의 완전한 네이티브 전송 차단으로 설명하지 않는다.

## 검사 범위

`integration_test/app_boot_smoke_test.dart`에 `LIFEAPP_VERIFY_OFFLINE` 검사 모드를 추가했다. 네트워크 차단은 테스트 내부 가짜 서비스가 아니라 별도 QA 가상기기의 OS 설정으로 수행한다. 테스트는 외부 TCP 연결 실패를 확인한 후 실제 main, 실제 provider/DB/시계/보안 저장소를 사용한다.

대상 흐름은 초기 안내 → 홈 → 2분 가능 시간 입력 → 1분 집중/1분 휴식 선택 → 실제 집중 시작 → 일시정지/화면 이동 → 최근 구성으로 복귀 → 실제 집중 60초 종료 → 기록 1건 확인 → 휴식 종료 → 암호화 백업 생성이다. 백업 파일 존재·메타데이터·과제 문자열 평문 부재·원본 기록 보존을 확인한다. 이 검사는 백업 파일을 다른 기기로 전송하거나 복구하는 검사가 아니다.

첫 Android 오프라인 실행에서 실제 60초 집중과 기록 1건 저장은 성공했으나 백업 이력 기록이 실패했다. Isar가 읽어 준 고정 길이 `backupHistory` 목록에 `insert`를 호출하던 기존 버그였다. `BackupService._appendLog`가 기존 목록을 변경하는 대신 새 목록을 만들고 최신 20건을 유지하도록 고쳤다. 성공/실패 이력 모두 같은 경로를 사용하며 고정 길이 목록 회귀 테스트를 추가했다. 이 수정 후 동일한 오프라인 조건에서 전체 흐름을 다시 실행해 통과했다.

최종 검증 결과:

| 검사 | 결과 |
|---|---|
| 전체 단위/위젯 테스트 | **304 통과 / 기존 skip 1** |
| 정적 분석 | **지적 0** |
| Android API 34 오프라인 통합 검사 | **1 통과**, 실제 60초 집중·기록 1건·암호화 백업 생성/원본 보존 |
| Android OS 네트워크 상태 | 비행기 모드, Wi-Fi/데이터 꺼짐, 실행 전후 활성 기본 네트워크 없음, 테스트 시작 시 외부 TCP 연결 실패 |
| Android 최종 병합 manifest | 자동 초기화 provider 제거, Analytics deactivated=true, Crashlytics 기본 false 확인 |
| 앱 프로세스의 Android 네이티브 로그 | Analytics manifest deactivated 확인. 로그만으로 전체 패킷 0회를 판정하지 않음 |
| iOS 개발용 시뮬레이터 빌드 | 백업 수정 포함 빌드 성공. 산출물 Info.plist의 수집 제어 값 확인 |
| 문서/패치 | `git diff --check`, 신규 상대 링크 확인 |

Android 검사는 새로 만든 `lifeapp_offline_20260919` AVD / `emulator-5580`에서 수행했다. 기존 사용자 기기·앱 데이터를 삭제하거나 호스트 네트워크 설정을 바꾸지 않았다. 알림 권한을 부여하지 않아 종료 알림은 예약하지 않았고, 타이머/기록 경로를 검사했다. 알림 전달·화면 잠금·장시간 백그라운드 검증으로 확대 해석하지 않는다.

화면 증거: [로컬 홈](artifacts/2026-09-19-local-bootstrap/android_full_app_home.png), [실제 60초 결과](artifacts/2026-09-19-local-bootstrap/android_full_app_study_result.png). 저장된 화면을 직접 확인했다.

실행 로그:

- `/tmp/life-bootstrap-all-tests.log`
- `/tmp/life-bootstrap-analyze.log`
- `/tmp/life-bootstrap-android-offline.log`
- `/tmp/life-bootstrap-android-network.txt`
- `/tmp/life-bootstrap-screens/app-native.log`
- `/tmp/life-bootstrap-ios-build.log`

재현: 새 개발용 가상기기의 네트워크를 끈 뒤 다음 명령을 사용한다. 기존 기록이 있으면 테스트가 중단되며 자동 초기화하지 않는다.

```sh
LIFEAPP_FLUTTER_ROOT=/Users/yumin/.cache/life-app-sdks/flutter-3.35.3 tool/flutterw test integration_test/app_boot_smoke_test.dart -d emulator-5580 --flavor dev --dart-define=FLAVOR=dev --dart-define=LIFEAPP_VERIFY_OFFLINE=true --no-pub --reporter expanded
```

통합 테스트가 생성한 APK는 테스트 실행기 포함 파일이다. 일반 개발용 앱은 기본 `lib/main.dart` 대상으로 별도 빌드한다.

## 공식 근거와 적용 한계

- [Android manifest 병합 규칙](https://developer.android.com/build/manage-manifests): 라이브러리가 제공하는 노드를 앱 manifest의 `tools:node="remove"`로 제거할 수 있다. 최종 병합 결과를 별도로 확인한다.
- [Android Analytics 수집 제어](https://firebase.google.com/docs/analytics/android/configure-data-collection), [Apple Analytics 수집 제어](https://firebase.google.com/docs/analytics/ios/configure-data-collection): 수집 기본값과 빌드 단위 deactivated 설정을 구분한다.
- [Flutter Crashlytics 선택적 보고](https://firebase.google.com/docs/crashlytics/flutter/customize-crash-reports): 네이티브 기본값을 끄는 방식과 지속되는 런타임 재정의, 이후 허용 시 저장된 보고 전송 가능성을 설명한다.
- 설치된 firebase_core 4.3.0의 `FLTFirebaseCorePlugin.m`, firebase_crashlytics 5.0.6의 `FLTFirebaseCrashlyticsPlugin.m`을 읽어 Apple 네이티브 등록 시 동작을 확인했다.

## 남은 범위

- iOS의 기기별 오프라인 동작 및 네이티브 시작/이전 Crashlytics 수집 허용 캐시 처리.
- 네트워크를 켠 상태의 전체 패킷/전송 시도 확인. 오프라인에서 동작하는 것과 온라인 상태에서 전송을 시도하지 않는 것은 다른 검사다.
- 백업 복구·다른 기기 전달, 실제 참가자 관찰 및 재사용 검증.
- 동기화·온라인 보상을 재활성화하기 전 재시도 수명·서버 오류 상태·인증/비용 제한 보완.

이 변경은 기존 Firebase 프로젝트 리소스·청구 계정·배포를 변경하지 않는다. 현재 청구액 0원이나 앱 전체 통신 0회를 주장하지 않는다.

## 일반 개발용 산출물

- Android: `build/observation/lifeapp-local-first-dev-20260919.apk`
- SHA-256: `3dbe9b80c1079afe453e4490d4b859e57694057b5ca2139ed62b15fcfc5bc910`
- 기본 `lib/main.dart`, dev flavor, debug 서명, 원격 기능 기본 false. 테스트 실행기 포함 APK와 구분한 관찰용 파일이며 스토어 배포용이 아니다.
- iOS: `build/ios/iphonesimulator/Runner.app`는 시뮬레이터용이며 실제 iPhone 설치 파일이 아니다.

새 QA 가상기기는 검사 후 종료했다. 클라우드 리소스·청구 계정 변경, 커밋·푸시·배포는 실행하지 않았다.
