Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS FirebaseFirestoreInternal Linkage Fix Context

## 현재 맥락

- current first blocker는 linker 단계의 `Framework 'FirebaseFirestoreInternal' not found`다.
- `health-Swift.h` compile blocker는 이미 해결됐다.
- `FBLPromises.framework`는 이번 시점에서 `last known fallback blocker`로만 유지한다.

## 고정 사실

- `cloud_firestore` pod는 `Firebase/Firestore`에 의존하고 `static_framework = true`다.
- `Pods-Runner.debug-prod.xcconfig`는 `-l"FirebaseFirestoreInternal"`와 `-weak_framework "FirebaseFirestoreInternal"`를 동시에 Runner에 주입한다.
- `Pods-Runner-frameworks.sh`와 frameworks xcfilelists는 `FirebaseFirestoreInternal.framework` embed를 기대한다.
- 현재 build 산출물에는 `build/ios/Debug-prod-iphonesimulator/FirebaseFirestoreInternal/libFirebaseFirestoreInternal.a`만 존재한다.

## 작업 규칙

- iOS linkage 문제만 다룬다.
- 한 번에 체크리스트 1개만 수행한다.
- 각 단계 후 체크리스트를 `완료`로 갱신한다.
- `pod install` 후 사라지는 일회성 수동 patch는 하지 않는다.
