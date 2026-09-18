# UI Productization iOS Simulator Launch Blocker Resolution Plan

- Status: Active
- Owner: Engineering / Design
- Last Updated: 2026-03-10

## 목표

- iOS simulator에서 `com.ymcompany.lifeapp`가 first frame까지 정상 진입하도록 복구한다.
- `FBLPromises.framework`가 왜 `Runner.app` bundle에 embed되지 않는지 원인을 정확히 고정한다.

## 실행 계획

1. `Podfile`, `Podfile.lock`, `Pods/Target Support Files`, `Generated.xcconfig`, `Runner.xcodeproj/project.pbxproj`, build settings를 다시 확인한다.
2. 실제 simulator 설치 번들과 build 산출물에서 `FBLPromises.framework` 포함 여부를 비교한다.
3. 원인이 `CocoaPods integration mismatch`인지, Firebase/FlutterFire packaging 문제인지 좁힌다.
4. 원인이 확인되면 가장 좁은 수정만 적용한다.
5. `flutter run`과 `xcrun simctl launch`로 재설치/재실행해 dyld crash 해소 여부를 확인한다.
6. findings/status/checklist 문서를 최신 상태로 동기화한다.

## 완료 기준

- `Runner.app/Frameworks`에 `FBLPromises.framework`가 포함된다.
- simulator launch 후 `Library not loaded: @rpath/FBLPromises.framework/FBLPromises`가 재현되지 않는다.
- 관련 review 문서들이 같은 상태를 반영한다.
