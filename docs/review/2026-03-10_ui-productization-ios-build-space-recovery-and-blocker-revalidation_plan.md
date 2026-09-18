Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS Build-Space Recovery And Blocker Revalidation Plan

## 목표

- iOS simulator build를 다시 끝까지 진행할 수 있도록 로컬 빌드 공간을 확보한다.
- 공간 확보 후 `flutter build ios --debug --simulator`를 다시 실행해, 현재 code-level blocker가 여전히 `FBLPromises.framework`인지 재판정한다.

## 실행 설계

1. 현재 디스크 사용량과 iOS/Xcode 재생성 가능 산출물의 실제 점유량을 확인해 삭제 범위를 고정한다.
2. source tree나 사용자 데이터가 아닌 재생성 가능한 빌드 산출물만 정리한다.
3. 우선 삭제 대상은 아래 3개 축으로 제한한다.
   - project-local iOS build cache: `/Users/yumin/development/Flutter_Project/life_app/build/ios/*`
   - Xcode module/build cache: `/Users/yumin/Library/Developer/Xcode/DerivedData/ModuleCache.noindex` 및 필요 시 small `Runner-*` / `Pods-*`
   - Flutter temp result bundle: `/var/folders/5h/1f0yff150ld49pp7ntdbl6l40000gn/T/flutter_tools.*`
4. 삭제 후 디스크 여유 공간을 다시 확인한다.
5. 충분한 headroom이 확보되면 `flutter build ios --debug --simulator --flavor prod -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`를 rerun한다.
6. build가 통과하면 `flutter run` 또는 `xcrun simctl launch`로 baseline `FBLPromises` launch blocker를 다시 판정한다.

## 완료 기준

- `No space left on device`가 build first blocker에서 사라진다.
- iOS simulator build가 Xcode 단계에서 더 진행되며, 다음 blocker가 환경이 아닌 code/runtime 이슈로 다시 확정된다.

## 제외 범위

- source tree 삭제
- `Pods/` 삭제
- Android 변경
- UI 수정
- broad CocoaPods integration 재설계
