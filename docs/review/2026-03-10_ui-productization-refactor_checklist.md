# UI Productization Refactor Checklist

- Status: Completed (Closed with follow-ups)
- Owner: Engineering / Design
- Last Updated: 2026-03-10
- Related:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-platform-followups_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-launch-blocker_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-cocoapods-integration-checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-fblpromises-runtime-linkage_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-build-blocker_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-persistence-fix_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-post-install-copy-failure-fix_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-copy-free-materialization-fix_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-build-space-recovery-and-blocker-revalidation_checklist.md`
  - `docs/design_review.md`

## 목적

이 체크리스트는 UI productization/refactor 트랙의 완료 범위와 남은 실행 항목을
한 번에 추적하기 위한 상태 문서입니다.

## 진행 체크리스트

- [완료] 1. 공통 프레임/표면/프리미티브 도입
  - `page_frame`, `glass_card`, `product_primitives`
- [완료] 2. 핵심 메인 화면 제품형 레이아웃 정리
  - Home / More / Account / Backup / Journal / Stats / Community
- [완료] 3. Timer/Sleep/Workout 상세 화면 구조 분리
  - main vs sections/rendering 분리
- [완료] 4. dialog / bottom sheet / snackbar 공통 문법 수렴
- [완료] 5. empty / error / info 상태 공통 피드백 카드 수렴
- [완료] 6. 남은 raw `Card(` 사용처 정리
  - `rg -n "\\bCard\\(" lib | sort` 결과 0건
- [완료] 7. 트랙 상태 문서화
  - `2026-03-10_ui-productization-refactor_status.md`
- [완료] 8. review/docs 인덱스 연결
  - `docs/review/README.md`, `docs/README.md`, `docs/design_review.md`
- [완료] 9. 모바일 시각 QA 문서 작성
  - `2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
- [완료] 10. 실제 모바일 시각 QA 실행 및 결과 동기화
  - Android simulator QA와 재검수 완료
  - Android `HealthPlugin` host activity follow-up runtime sanity 완료
  - iOS simulator launch gate 재검수 완료
  - 상태/후속 이슈는 관련 review 문서에 반영됨

## 완료 근거

- 공통 primitive/레이아웃 적용 범위는 상태 문서에 정리됨:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
- 최신 raw `Card(` 스캔 결과:
  - `lib/` 기준 직접 `Card(` 사용처 없음
- 반복 검증:
  - `flutter analyze`
  - `flutter build macos --debug --flavor prod --dart-define=FLAVOR=prod`
- 모바일 QA 실행/재검수 문서:
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-visual-qa.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-execution_checklist.md`

## 후속 추적 이슈

1. iOS simulator build/launch blocker 해소
   - dedicated follow-up: `2026-03-10_ui-productization-ios-launch-blocker_checklist.md`
   - integration follow-up: `2026-03-10_ui-productization-ios-cocoapods-integration-checklist.md`
   - runtime linkage follow-up: `2026-03-10_ui-productization-ios-fblpromises-runtime-linkage_checklist.md`
   - grpc modulemap follow-up: `2026-03-10_ui-productization-ios-grpc-modulemap-build-blocker_checklist.md`
   - grpc modulemap persistence follow-up: `2026-03-10_ui-productization-ios-grpc-modulemap-persistence-fix_checklist.md`
   - grpc post-install copy failure follow-up: `2026-03-10_ui-productization-ios-grpc-post-install-copy-failure-fix_checklist.md`
   - grpc copy-free materialization follow-up: `2026-03-10_ui-productization-ios-grpc-copy-free-materialization-fix_checklist.md`
   - build-space recovery follow-up: `2026-03-10_ui-productization-ios-build-space-recovery-and-blocker-revalidation_checklist.md`
   - health generated header export follow-up: `2026-03-10_ui-productization-ios-health-pod-generated-header-export-fix_checklist.md`
   - FirebaseFirestoreInternal linkage fix follow-up: `2026-03-10_ui-productization-ios-firebasefirestoreinternal-linkage-fix_checklist.md`
   - Status: Resolved in platform follow-up
   - `copy-free materialization` 이후 internal `pod install`과 `post_integrate` copy failure는 해소됐고, build-space recovery로 `No space left on device`도 제거됨
   - `HealthPlugin.m` import fallback 수정으로 `health-Swift.h` compile blocker는 해소됐음
   - FirebaseFirestoreInternal linkage 보정 후 `flutter build ios --debug --simulator`와 `xcrun simctl launch`가 모두 통과했음
   - `FBLPromises.framework` dyld crash도 final rerun에서 재현되지 않아 blocker 목록에서 제거함
