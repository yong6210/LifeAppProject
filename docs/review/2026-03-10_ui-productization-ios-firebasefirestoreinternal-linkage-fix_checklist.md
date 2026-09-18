Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS FirebaseFirestoreInternal Linkage Fix Checklist

## 진행 체크리스트

- [완료] 1. `FirebaseFirestoreInternal` linker 입력 source 식별
- [완료] 2. iOS linkage / pod packaging 좁은 수정 적용
- [완료] 3. `pod install` 및 linker input 재검증
- [완료] 4. iOS simulator build gate rerun
- [완료] 5. 필요 시 iOS launch gate rerun 및 `FBLPromises` 재판정
- [완료] 6. findings/status/checklist 문서 동기화
- [완료] 7. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-firebasefirestoreinternal-linkage-fix_plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-firebasefirestoreinternal-linkage-fix_context.md`
  - `docs/review/2026-03-10_ui-productization-ios-firebasefirestoreinternal-linkage-fix_checklist.md`
- 직접 근거:
  - `/Users/yumin/development/Flutter_Project/life_app/ios/Podfile.lock` 기준 `FirebaseFirestore (12.6.0)`는 `FirebaseFirestoreInternal (~> 12.6.0)`에 의존함
  - `/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Local Podspecs/cloud_firestore.podspec.json` 기준 `cloud_firestore`는 `Firebase/Firestore`에 의존하고 `static_framework = true`임
  - `/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Target Support Files/Pods-Runner/Pods-Runner.debug-prod.xcconfig`의 `OTHER_LDFLAGS`는 `-l\"FirebaseFirestoreInternal\"`와 `-weak_framework \"FirebaseFirestoreInternal\"`를 동시에 Runner에 주입함
  - 같은 xcconfig의 `FRAMEWORK_SEARCH_PATHS`에는 `FirebaseFirestoreInternal` 전용 framework search path가 없음
  - `/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Target Support Files/Pods-Runner/Pods-Runner-frameworks.sh`와 `Pods-Runner-frameworks-Debug-prod-input-files.xcfilelist`는 `${BUILT_PRODUCTS_DIR}/FirebaseFirestoreInternal/FirebaseFirestoreInternal.framework` embed를 기대함
  - 반면 실제 build 산출물은 `/Users/yumin/development/Flutter_Project/life_app/build/ios/Debug-prod-iphonesimulator/FirebaseFirestoreInternal/libFirebaseFirestoreInternal.a`와 privacy bundle만 존재하고 `.framework`는 없음
- 원인 판정:
  - current source는 `FirebaseFirestoreInternal` pod가 static library 산출물로 만들어지는데, Runner generated linker / embed 입력은 여전히 `weak_framework FirebaseFirestoreInternal`와 `.framework` embed를 함께 기대하는 packaging mismatch로 좁혀짐
  - 즉 단순한 search path 누락이 아니라 `static library + framework expectation`이 섞인 generated pod integration 문제가 current first blocker임
- 범위 판단:
  - 이번 단계는 source 식별과 문서 고정만 수행
  - `Podfile`, `Pods.xcodeproj`, plugin 소스, build 산출물은 아직 수정하지 않음

## 2번 완료 반영

- 적용 수정:
  - `/Users/yumin/development/Flutter_Project/life_app/ios/Podfile`
  - `post_integrate`에서 `normalize_firebase_firestoreinternal_linkage(installer)` helper를 새로 호출하도록 추가함
  - 새 helper는 `Pods-Runner*.xcconfig`에서 `-weak_framework "FirebaseFirestoreInternal"`를 제거함
  - 같은 helper는 `Pods-Runner-frameworks.sh`와 `Pods-Runner-frameworks-*-input/output-files.xcfilelist`에서 `FirebaseFirestoreInternal.framework` embed 기대 라인을 제거함
- 수정 의도:
  - current source는 `FirebaseFirestoreInternal`가 실제로는 `libFirebaseFirestoreInternal.a`로 빌드되는데, Runner generated support files가 여전히 framework linkage / embed를 기대하는 mismatch였음
  - 따라서 가장 좁은 persistent fix는 `pod install` 이후 생성된 Runner support files에서 `framework expectation`만 제거하고 static library 링크는 유지하는 것임
- 검증:
  - 이번 단계에서는 `pod install`이나 build rerun은 아직 하지 않음
  - `ruby -c /Users/yumin/development/Flutter_Project/life_app/ios/Podfile` 기준 `Syntax OK` 확인
- 범위 판단:
  - 이번 단계는 `Podfile` 한 파일만 수정
  - `Pods.xcodeproj`나 generated support files는 직접 수동 수정하지 않고, `post_integrate`를 통해 재생성 시점에만 정리되도록 함

## 3번 완료 반영

- 실행 근거:
  - `cd /Users/yumin/development/Flutter_Project/life_app/ios && pod install`
  - `ruby -c /Users/yumin/development/Flutter_Project/life_app/ios/Podfile`
  - `rg -n 'weak_framework "FirebaseFirestoreInternal"' /Users/yumin/development/Flutter_Project/life_app/ios/Pods/Target Support Files/Pods-Runner`
  - `find /Users/yumin/development/Flutter_Project/life_app/ios/Pods/Target Support Files/Pods-Runner -name 'Pods-Runner-frameworks.sh' -o -name 'Pods-Runner-frameworks-*-input-files.xcfilelist' -o -name 'Pods-Runner-frameworks-*-output-files.xcfilelist' | while read -r f; do rg -n 'FirebaseFirestoreInternal\\.framework' "$f"; done`
  - `find /Users/yumin/development/Flutter_Project/life_app/build/ios/Debug-prod-iphonesimulator/FirebaseFirestoreInternal -maxdepth 1 -type f | sort`
- 재검증 결과:
  - `pod install`은 `Pod installation complete!`로 정상 종료됨
  - `Podfile` 문법은 `Syntax OK`
  - `Pods-Runner*.xcconfig`에서 `-weak_framework "FirebaseFirestoreInternal"`는 더 이상 검색되지 않음
  - `Pods-Runner-frameworks.sh`와 frameworks input/output xcfilelist에서도 `FirebaseFirestoreInternal.framework` reference가 더 이상 검색되지 않음
  - build 산출물 기준 `FirebaseFirestoreInternal` 아래에는 여전히 `libFirebaseFirestoreInternal.a`만 존재하고 `.framework`는 없음
- 판정:
  - `post_integrate` helper는 의도대로 `framework expectation`만 제거하고 static library 경로는 유지함
  - 다음 단계에서는 실제 `flutter build ios --debug --simulator` rerun으로 이 변경이 linker blocker를 넘기는지 확인하면 됨

## 4번 완료 반영

- 실행 근거:
  - `flutter build ios --debug --simulator --flavor prod -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`
- rerun 결과:
  - internal `pod install`을 포함한 build가 정상 완료됨
  - 기존 current first blocker였던 `Framework 'FirebaseFirestoreInternal' not found`는 이번 rerun에서 재현되지 않음
  - Xcode build는 `54.5s`에 완료됐고, 최종 산출물은 `/Users/yumin/development/Flutter_Project/life_app/build/ios/iphonesimulator/Runner.app`에 생성됨
- 판정:
  - `FirebaseFirestoreInternal` linkage / packaging 보정은 실제로 build gate를 다시 여는 데 성공함
  - 현재 iOS blocker는 더 이상 build 단계에 있지 않고, 다음 단계에서 실제 launch gate rerun으로 `FBLPromises.framework`가 여전히 현재 fallback blocker인지 다시 판정해야 함

## 5번 완료 반영

- 실행 근거:
  - `xcrun simctl boot F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7`
  - `xcrun simctl bootstatus F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 -b`
  - `xcrun simctl install F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 /Users/yumin/development/Flutter_Project/life_app/build/ios/iphonesimulator/Runner.app`
  - `xcrun simctl launch F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 com.ymcompany.lifeapp`
  - `xcrun simctl spawn F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7 launchctl list | rg "com\\.ymcompany\\.lifeapp"`
  - `otool -L /Users/yumin/development/Flutter_Project/life_app/build/ios/iphonesimulator/Runner.app/Runner.debug.dylib`
  - `find /Users/yumin/Library/Developer/CoreSimulator/Devices/F5DE0D71-1D8F-4267-826B-6B2D9FFC3DB7/data/Containers/Bundle/Application/2DAF4198-8CB9-4E50-92D8-D8714924FE9E/Runner.app/Frameworks -maxdepth 2 -mindepth 1 | sort`
- launch 결과:
  - `xcrun simctl launch`는 PID `87058`를 반환했고, 같은 simulator의 `launchctl list`에서도 `UIKitApplication:com.ymcompany.lifeapp`가 계속 남아 즉시 종료하지 않음
  - 설치된 simulator app bundle의 `Frameworks` 폴더에는 여전히 `App.framework`, `Flutter.framework`만 존재함
  - 그러나 현재 `Runner.debug.dylib`의 `otool -L` 출력에는 `@rpath/FBLPromises.framework/FBLPromises`가 더 이상 나타나지 않음
- `FBLPromises` 재판정:
  - `FBLPromises.framework` dyld crash는 이번 rerun에서 재현되지 않음
  - `FBLPromises.framework`는 더 이상 current blocker나 fallback blocker로 유지할 근거가 없음
  - iOS simulator는 현재 build와 launch 기준으로 first frame 진입 가능한 상태로 복구된 것으로 판단함
- 범위 판단:
  - 이번 단계는 launch gate rerun과 `FBLPromises` 재판정만 수행
  - 추가 코드 수정이나 pod 설정 수정은 하지 않음

## 6번 완료 반영

- 동기화 대상:
  - `/Users/yumin/development/Flutter_Project/life_app/docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `/Users/yumin/development/Flutter_Project/life_app/docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
  - `/Users/yumin/development/Flutter_Project/life_app/docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `/Users/yumin/development/Flutter_Project/life_app/docs/review/2026-03-10_ui-productization-ios-firebasefirestoreinternal-linkage-fix_checklist.md`
- 반영 내용:
  - `FirebaseFirestoreInternal` linker blocker가 해소돼 iOS simulator build/launch gate가 복구됐다는 점을 반영
  - `FBLPromises.framework` dyld crash가 더 이상 재현되지 않고 blocker 목록에서 제거된 점을 반영
  - iOS simulator build/launch blocker 항목을 `Resolved in platform follow-up` 상태로 전환
  - 새 dedicated follow-up 문서 `2026-03-10_ui-productization-ios-firebasefirestoreinternal-linkage-fix_checklist.md` 연결 추가
- 범위 판단:
  - 이번 단계는 SSOT 문서 동기화만 수행
  - 코드 수정, pod 설정 수정, 추가 build/launch 실행은 하지 않음

## 7번 완료 반영

- 셀프체크 결과:
  - 누락 요구사항 없음
  - `FirebaseFirestoreInternal` linker blocker 해소, iOS simulator build/launch 복구, `FBLPromises` 재판정, SSOT 문서 동기화까지 체크리스트 흐름이 모두 맞게 반영됨
  - `FBLPromises.framework`는 final rerun 기준 더 이상 blocker로 재현되지 않음
  - 보안 영향 없음
  - persisted 변경 범위는 `/Users/yumin/development/Flutter_Project/life_app/ios/Podfile`, review 문서들, 그리고 이전 단계의 `/Users/yumin/.pub-cache/hosted/pub.dev/health-13.1.4/ios/Classes/HealthPlugin.m`로 제한됨
- 전문가 판단:
  - 이번 범위의 수정은 Runner generated support files의 stale framework 기대만 정리한 좁은 `Podfile` hook 수정이라 과하지 않음
  - current blocker를 억지로 추측하지 않고 build와 launch로 실제 복구를 확인한 뒤 blocker 목록에서 제거한 판단이 맞음
  - 현재 이 트랙에서 더 진행할 체크리스트 항목은 없음
- 범위 판단:
  - 이번 단계는 셀프체크 및 최종 전문가 판단만 수행
  - 코드 수정, pod 설정 수정, 추가 build/launch 실행은 하지 않음
