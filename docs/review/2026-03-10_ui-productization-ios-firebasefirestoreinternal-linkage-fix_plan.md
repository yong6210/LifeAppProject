Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS FirebaseFirestoreInternal Linkage Fix Plan

## 목표

- iOS simulator build의 current first blocker인 `Framework 'FirebaseFirestoreInternal' not found`를 해소한다.

## 실행 계획

1. `FirebaseFirestoreInternal`가 Runner linker 입력에 어떤 형태로 들어오는지 확인한다.
2. `pod packaging`, `OTHER_LDFLAGS`, framework embed/input list, build 산출물 형태를 대조해 실제 mismatch를 좁힌다.
3. 원인이 확정되면 `Podfile` 또는 pod integration 쪽의 가장 좁은 수정만 적용한다.
4. `pod install -> flutter build ios --debug --simulator --flavor prod ...` 순서로 재검증한다.
5. build가 통과할 때만 `flutter run` 또는 `xcrun simctl launch`로 launch gate를 다시 판정한다.

## 완료 기준

- `Framework 'FirebaseFirestoreInternal' not found`가 사라진다.
- iOS simulator build가 launch 가능한 산출물 생성 단계까지 진행한다.
- 그 뒤 `FBLPromises.framework`가 여전히 blocker인지 재판정 가능해진다.
