Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS FBLPromises Runtime Linkage Root-Cause Fix Checklist

## 진행 체크리스트

- [완료] 1. 설치 bundle과 build 산출물의 `FBLPromises` runtime linkage source 식별
- [완료] 2. linkage source 기준 좁은 iOS integration 수정 적용
- [완료] 3. `pod install` 및 build 산출물 linkage 재검증
- [완료] 4. iOS simulator launch gate 재검증
- [완료] 5. findings/status/checklist 문서 동기화
- [완료] 6. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-fblpromises-runtime-linkage_plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-fblpromises-runtime-linkage_context.md`
  - `docs/review/2026-03-10_ui-productization-ios-fblpromises-runtime-linkage_checklist.md`
- 설치 bundle 확인:
  - 실제 simulator app bundle `Runner.app/Frameworks`에는 `App.framework`, `Flutter.framework`만 존재함
  - `Runner.app/Runner`는 `@rpath/Runner.debug.dylib`만 로드하고 `Runner.app/Frameworks/App.framework/App`는 추가 pod dependency가 없음
- runtime linkage source 확인:
  - `Runner.app/Runner.debug.dylib`와 `build/ios/Debug-prod-iphonesimulator/Runner.app/Runner.debug.dylib`에 동일한 `LC_LOAD_DYLIB`가 존재함
  - 여기에는 `@rpath/FBLPromises.framework/FBLPromises`, `@rpath/FirebaseAuth.framework/FirebaseAuth`, `@rpath/Promises.framework/Promises`, `@rpath/audio_session.framework/audio_session`, `@rpath/health.framework/health` 등 다수의 pod/plugin framework load command가 직접 들어 있음
  - `LC_RPATH`에는 `@executable_path/Frameworks`가 포함되어 있어 install bundle의 `Frameworks` 디렉터리를 runtime lookup 대상으로 삼음
- build 산출물 성격 확인:
  - `build/ios/Debug-prod-iphonesimulator` 아래에는 `FBLPromises.framework`, `FirebaseAuth.framework`, `health.framework`, `audio_session.framework` 등 framework bundle이 생성됨
  - 그러나 각 framework binary는 `file` 기준 `current ar archive`로 판별되어 Mach-O dylib가 아니라 static archive임
- link 입력 확인:
  - `ios/Pods/Target Support Files/Pods-Runner/Pods-Runner.debug-prod.xcconfig`는 `FRAMEWORK_SEARCH_PATHS`로 위 framework build dir들을 주입함
  - 같은 xcconfig의 `OTHER_LDFLAGS`는 `-framework "FBLPromises"`, `-framework "FirebaseAuth"`, `-framework "Promises"`, `-framework "audio_session"`, `-framework "health"` 등 다수의 framework link flag를 `Runner` link 단계에 넣음
- 결론:
  - `FBLPromises` runtime linkage source는 nested framework나 `App.framework`가 아니라 `Runner.debug.dylib` 자체임
  - 그 load command는 CocoaPods generated xcconfig가 `Runner` link 단계에 framework 기반 link input을 주입하면서 형성된 것으로 보임
  - 다음 단계는 embed phase 반복 패치가 아니라 `Runner.debug.dylib`에 잘못 남는 dynamic framework load command를 없애거나, 그에 맞는 persistent embed 전략으로 전환하는 것임

## 2번 완료 반영

- 적용 수정:
  - `ios/Podfile`에서 전역 `use_frameworks! :linkage => :static`를 제거함
  - `use_modular_headers!`와 기존 `post_install`은 유지함
- 수정 의도:
  - 현재 문제는 CocoaPods가 `Runner` link 단계에 `-framework "FBLPromises"` 같은 framework 기반 입력을 주입해 `Runner.debug.dylib`에 dynamic load command가 남는 점임
  - 전역 `use_frameworks! :linkage => :static`를 제거하면 pods를 framework packaging 대신 static library 중심으로 통합하게 되어, `Runner`의 framework-style runtime dependency를 줄이는 방향이 됨
- 근거:
  - 다수 FlutterFire plugin podspec은 `s.static_framework = true`를 직접 선언하고 있어 전역 `use_frameworks!`가 없어도 static integration 성격은 유지됨
  - `isar_flutter_libs`는 `s.vendored_frameworks = 'isar.xcframework'`를 사용하지만, 이는 별도 vendored xcframework이고 전역 `use_frameworks!` 유지 필요성을 직접 뜻하지 않음
- 검증:
  - `ruby -c ios/Podfile` -> `Syntax OK`
  - `git diff -- ios/Podfile` 기준 persisted 변경은 `use_frameworks! :linkage => :static` 제거 1건으로 제한됨
- 범위 판단:
  - 이번 단계는 `Podfile` integration policy 수정만 수행
  - 실제 `pod install` 성공 여부와 생성되는 linkage 변화는 3번에서 검증해야 함

## 3번 완료 반영

- 실행 근거:
  - `pod install`
  - `flutter build ios --debug --simulator --flavor prod -t tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`
  - `rg -n "FRAMEWORK_SEARCH_PATHS|OTHER_LDFLAGS|LD_RUNPATH_SEARCH_PATHS" ios/Pods/Target Support Files/Pods-Runner/Pods-Runner.debug-prod.xcconfig`
  - `otool -L build/ios/Debug-prod-iphonesimulator/Runner.app/Runner.debug.dylib`
- `pod install` 결과:
  - install은 정상 완료됨
  - 새 `Pods-Runner.debug-prod.xcconfig`에서 pod link 입력이 기존 `-framework "FBLPromises"` 스타일에서 `-l"PromisesObjC"`, `-l"FirebaseAuth"`, `-l"audio_session"` 같은 library 스타일로 바뀜
  - `FRAMEWORK_SEARCH_PATHS`도 대부분 pod build dir가 빠지고 static xcframework 관련 경로 위주로 축소됨
  - `project.pbxproj`에는 여전히 `[CP] Embed Pods Frameworks`가 없고 `[CP] Copy Pods Resources`만 유지됨
- build 결과:
  - `flutter build ios --debug --simulator`는 Xcode build 단계에서 실패함
  - 직접 오류는 `module map file '/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap' not found`
  - 실제 파일 시스템에도 해당 modulemap은 존재하지 않음
- build 산출물 판정:
  - `build/ios/Debug-prod-iphonesimulator/Runner.app/Runner.debug.dylib`는 여전히 이전 `@rpath/FBLPromises.framework/FBLPromises` 등 framework load command를 유지함
  - 이 파일의 mtime은 `Mar 10 13:44:24 2026`으로, 이번 실패 build에서 새롭게 갱신된 최종 산출물로 보기 어려움
  - 따라서 이번 단계에서 확인된 것은 `Podfile` 변경이 CocoaPods generated xcconfig는 바꿨지만, fresh build output linkage 검증은 새 build blocker 때문에 완료되지 못했다`는 점임
- 결론:
  - 방향성 자체는 맞음. CocoaPods generated link flags는 framework 기반에서 library 기반으로 내려감
  - 하지만 simulator build가 `gRPC-Core.modulemap` 누락으로 새로 막혔기 때문에, 다음 단계 launch gate 재검증은 현재 상태로는 blocked에 가까움
  - 다음 수정은 `use_frameworks!` 제거가 만든 build-system side effect를 좁게 해결하는 쪽이어야 함

## 4번 완료 반영

- 실행 근거:
  - `flutter run -d F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --flavor prod --dart-define=FLAVOR=prod`
- 확인 결과:
  - launch gate 재검증은 Xcode build 단계에서 즉시 차단됨
  - 직접 오류는 `module map file '/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap' not found`
  - `flutter run`은 `Could not build the application for the simulator`와 `Error launching application on iPhone 16`으로 종료돼 fresh install과 actual launch 단계까지 도달하지 못함
- 판정:
  - 현재 checkpoint에서 iOS simulator launch gate의 1차 blocker는 더 이상 `FBLPromises` dyld crash 단독이 아니라, 그 이전 단계의 `gRPC-Core.modulemap` build failure임
  - 따라서 `Podfile` 변경 이후 경로에서 실제 simulator launch 성공 여부를 판단하려면 먼저 이 build blocker를 해소해야 함

## 5번 완료 반영

- 동기화 대상:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
- 반영 결과:
  - refactor status 문서에 runtime linkage follow-up 결과를 추가하고, 현재 iOS 잔여 이슈를 `gRPC modulemap build blocker -> baseline FBLPromises dyld crash`의 2단 구조로 재정의
  - mobile QA findings의 `B1` evidence와 handling note에 runtime linkage follow-up 결과를 추가
  - refactor checklist의 관련 문서와 후속 추적 이슈에 runtime linkage checklist를 연결
- 범위 판단:
  - 이번 단계는 SSOT 문서 동기화만 수행
  - 코드 수정이나 추가 build/run 실행은 포함하지 않음

## 6번 완료 반영

- 셀프체크 결과:
  - 누락 요구사항 없음. runtime linkage source 식별, `Podfile` 좁은 수정, `pod install` 재검증, simulator launch gate 재검증, SSOT 문서 동기화를 체크리스트 순서대로 모두 수행함
  - 예외 처리 및 로직 위험은 남아 있음. `use_frameworks!` 제거로 CocoaPods link flags는 기대 방향으로 바뀌었지만, 현재 fresh build는 `gRPC-Core.modulemap` 누락으로 막혀 있어 이 경로는 아직 완료 상태가 아님
  - 보안 영향 없음. 이번 트랙은 iOS build/integration 설정과 review 문서만 다뤘고 앱 보안 로직, 인증 흐름, 네트워크 처리에는 변경이 없음
- 최종 검증:
  - `ruby -c ios/Podfile` -> `Syntax OK`
  - `git diff --stat -- ios/Podfile ios/Podfile.lock ...` 기준 persisted 코드 변경은 `ios/Podfile`, `ios/Podfile.lock` 2건으로 제한됨
  - `git status --short -- ...` 기준 이 트랙 문서와 refactor SSOT 문서들은 현재 untracked 상태이며, 코드 변경은 `ios/Podfile`, `ios/Podfile.lock`만 tracked modification으로 남아 있음
- 전문가 판단:
  - 이번 트랙은 `FBLPromises` dyld crash의 직접 원인 축을 `Runner.debug.dylib` runtime linkage로 좁히는 데는 성공했고, `use_frameworks!` 제거로 CocoaPods generated link flags가 실제로 framework 중심에서 library 중심으로 내려가는 것도 확인함
  - 다만 그 수정 경로는 즉시 `gRPC-Core.modulemap` build blocker를 노출했고, 따라서 현재 열린 iOS 이슈는 `build blocker -> baseline dyld crash`의 2단 구조로 보는 것이 정확함
  - 이 체크리스트는 여기서 종료 가능하지만, 실제 후속 구현을 계속하려면 다음 범위는 `gRPC private modulemap generation / header search path fix`에 대한 새 계획서로 분리하는 편이 맞음
