Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS gRPC Copy-Free Materialization Fix Checklist

## 진행 체크리스트

- [완료] 1. `copy-free materialization` 최소 수정 방향 확정
- [완료] 2. `FileUtils.cp` 제거 또는 symlink-only helper 수정 적용
- [완료] 3. `pod install` 및 legacy path/link 상태 재검증
- [완료] 4. iOS simulator build gate 재검증
- [완료] 5. findings/status/checklist 문서 동기화
- [완료] 6. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-grpc-copy-free-materialization-fix_plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-copy-free-materialization-fix_context.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-copy-free-materialization-fix_checklist.md`
- 현재 helper 상태:
  - `ios/Podfile`은 `materialize_grpc_legacy_private_headers(installer)` helper를 유지하고 있음
  - helper 내부에는 여전히 `FileUtils.cp(grpc_modulemap_source, File.join(grpc_headers_legacy, 'gRPC-Core.modulemap'))`가 남아 있음
  - `post_install`에서는 helper를 호출하지 않고, `post_integrate`에서만 helper를 호출함
- 직접 근거:
  - `ios/Pods/Headers/Private/grpc`는 실제 존재하며 `ios/Pods/Headers/Private/gRPC-Core/grpc`를 가리키는 symlink임
  - `ios/Pods/Headers/Private/gRPC-Core/grpc/gRPC-Core.modulemap`는 `lexists=True`, `exists=False`인 broken symlink임
  - 현재 readlink 값은 `../../../Target Support Files/gRPC-Core/gRPC-Core.modulemap`임
  - 이 symlink가 resolve되는 실제 경로는 `ios/Pods/Headers/Target Support Files/gRPC-Core/gRPC-Core.modulemap`로 잘못됨
  - source modulemap `ios/Pods/Target Support Files/gRPC-Core/gRPC-Core.modulemap`는 실제 존재함
  - target dir 기준 올바른 relative path는 `../../../../Target Support Files/gRPC-Core/gRPC-Core.modulemap`임
- 방향 판정:
  - current first blocker는 `hook ordering`보다 `helper 내부 copy 방식`과 `broken modulemap symlink` 조합으로 좁혀짐
  - legacy dir 자체는 이미 symlink로 materialize 되므로, 다음 최소 수정은 `FileUtils.cp(...)`를 제거하고 `gRPC-Core.modulemap`도 올바른 symlink로 재생성하는 copy-free materialization임
  - 즉 `ios/Pods/Headers/Private/gRPC-Core/grpc/gRPC-Core.modulemap` destination을 안전하게 제거 후, source modulemap을 가리키는 정확한 symlink로 다시 만드는 방식이 최소 범위임
- 범위 판단:
  - 이번 단계는 수정 방향 확정과 문서 고정만 수행
  - `ios/Podfile` 수정, `pod install`, `flutter build` 재실행은 아직 하지 않음

## 2번 완료 반영

- 적용 수정:
  - `ios/Podfile`
  - `require 'pathname'` 추가
  - `materialize_grpc_legacy_private_headers(installer)` helper에서 `FileUtils.cp(...)` 제거
  - `grpc_modulemap_link = ios/Pods/Headers/Private/gRPC-Core/grpc/gRPC-Core.modulemap`를 직접 대상으로 잡고, 기존 파일 또는 symlink를 제거한 뒤 새 symlink로 재생성하도록 변경
  - source modulemap에서 target dir 기준 상대 경로를 `Pathname.relative_path_from(...)`로 계산해 symlink target으로 사용하도록 변경
- 수정 의도:
  - current first blocker를 만들던 `copy` 자체를 제거하고, legacy dir symlink와 modulemap symlink만으로 `grpc` legacy path를 만족시키는 copy-free materialization으로 전환
  - broken symlink를 고정 문자열로 다시 만들지 않고, 실제 source/target 위치 기준으로 상대 경로를 계산해 재생성하도록 바꿔 경로 계산 실수를 줄임
- 검증:
  - `ruby -c /Users/yumin/development/Flutter_Project/life_app/ios/Podfile` -> `Syntax OK`
  - 이번 단계에서는 `pod install`, legacy path 재확인, `flutter build`는 아직 실행하지 않음
- 범위 판단:
  - 이번 단계는 `ios/Podfile` helper 한 곳만 수정
  - 실제 materialization 결과와 build gate 회복 여부는 의도적으로 3번과 4번에서 분리 검증

## 3번 완료 반영

- 실행 근거:
  - `cd /Users/yumin/development/Flutter_Project/life_app/ios && pod install`
  - `python3` 기준 symlink / modulemap 존재 상태 재확인
  - `ls -la /Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private | rg 'grpc|gRPC-Core'`
- 재검증 결과:
  - `pod install`은 `Pod installation complete!`로 정상 종료됨
  - `/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/grpc`는 실제 존재하며 `/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/gRPC-Core/grpc`를 가리키는 symlink로 유지됨
  - `/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/gRPC-Core/grpc/gRPC-Core.modulemap`는 이번에는 `exists=True`, `lexists=True`인 정상 symlink로 materialize 됨
  - readlink 값은 `../../../../Target Support Files/gRPC-Core/gRPC-Core.modulemap`이고, resolve 결과는 실제 source modulemap `/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Target Support Files/gRPC-Core/gRPC-Core.modulemap`로 정확히 연결됨
  - legacy path `/Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap`도 같은 source modulemap으로 정상 resolve 됨
- 판정:
  - `copy-free materialization`은 manual `pod install` 기준으로는 정상 동작함
  - current next step은 더 이상 legacy path materialization이 아니라, 이 상태에서 `flutter build ios --debug --simulator`가 internal `pod install`에서도 동일하게 통과하는지 확인하는 것임
- 범위 판단:
  - 이번 단계는 `pod install` 및 symlink 상태 재검증만 수행
  - iOS simulator build gate 재검증은 아직 하지 않음

## 4번 완료 반영

- 실행 근거:
  - `flutter build ios --debug --simulator --flavor prod -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`
  - `df -h / /Users/yumin/Library/Developer`
  - `du -sh /Users/yumin/Library/Developer/Xcode/DerivedData`
- 재검증 결과:
  - internal `pod install`은 이번에는 정상 통과했고, 이전 first blocker였던 `post_integrate` `FileUtils.cp(...)` failure는 재현되지 않음
  - build는 `Running Xcode build...` 단계까지 실제 진행됨
  - 새 first blocker는 Xcode build 중 발생한 `No space left on device`임
  - 직접 오류는 다음 두 축으로 재현됨
  - `Could not write dependency graph ... because the volume "Macintosh HD" is out of space`
  - `unable to open output file ... ModuleCache.noindex/... .pcm: 'No space left on device'`
  - result bundle 저장도 `NSPOSIXErrorDomain Code=28 "No space left on device"`로 실패함
- 환경 근거:
  - build 실패 시점의 `/`와 `/System/Volumes/Data` 남은 공간은 `116Mi`뿐이었음
  - build 실패 직후 `DerivedData/Runner-fqmwkjywtjvzhrbupfazvcrqhcdn`가 `30G`까지 커졌음
  - 체크리스트 기록을 위해 해당 failed DerivedData를 정리한 뒤 현재 남은 공간은 `30Gi`, 현재 `DerivedData` 사용량은 `2.1G`로 복구됨
- 판정:
  - `copy-free materialization` 변경으로 `grpc` helper blocker는 실제로 해소됨
  - 현재 iOS simulator build gate의 first blocker는 코드/Pod 설정이 아니라 로컬 디스크 공간 부족으로 이동함
  - 따라서 다음 단계는 이 상태를 SSOT에 동기화하는 것임

## 5번 완료 반영

- 동기화 대상:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-copy-free-materialization-fix_checklist.md`
- 반영 내용:
  - 새 follow-up 문서 `2026-03-10_ui-productization-ios-grpc-copy-free-materialization-fix_checklist.md` 연결 추가
  - current first blocker를 `internal pod install post_integrate copy failure`에서 `Xcode build 단계의 로컬 디스크 공간 부족`으로 갱신
  - `copy-free materialization` 변경으로 `grpc` helper blocker가 해소됐고, baseline fallback `FBLPromises` dyld crash는 마지막 확인 기준 후행 blocker로 남아 있다는 점을 SSOT 문구에 반영
  - build 실패 시점 디스크 공간 부족과 failed DerivedData 정리로 공간을 복구한 사실을 상태 문서에 반영
- 범위 판단:
  - 이번 단계는 문서 동기화만 수행
  - 코드, Pod 설정, build 재실행은 추가로 하지 않음

## 6번 완료 반영

- 셀프체크 기준:
  - 누락 요구사항:
    - 체크리스트 1~5의 실행 근거가 모두 문서에 남아 있음
    - `copy-free materialization` 적용, `pod install` 재검증, `flutter build` 재검증, SSOT 동기화까지 순서대로 완료됨
  - 예외 처리/로직 위험:
    - persisted 코드 변경은 `ios/Podfile`의 `use_frameworks! :linkage => :static` 제거, `grpc` legacy helper 추가, `post_integrate` hook 유지, `FileUtils.cp(...)` 제거, `Pathname` 기반 symlink-only materialization 도입, 그리고 그에 따른 `ios/Podfile.lock` checksum 변경으로 제한됨
    - 현재 남은 위험은 코드상 `grpc` helper failure가 아니라 로컬 디스크 공간 부족과 baseline fallback `FBLPromises` dyld crash 재판정 필요로 축소됨
  - 보안 영향:
    - 권한, 인증, 네트워크 비밀값, 사용자 데이터 처리에는 영향 없음
  - 문서 일관성:
    - `refactor status`, `mobile QA findings`, `refactor checklist`, 현재 checklist가 모두 같은 first blocker 서술을 사용함
- 전문가 판단:
  - 이번 트랙의 핵심 성과는 `internal pod install post_integrate copy failure`를 제거하고, iOS first blocker를 실제 환경 이슈인 `No space left on device`까지 전진시킨 점임
  - `grpc` helper는 현재 목적 범위에서 충분히 좁게 수정됐고, manual `pod install`과 `flutter build`의 internal `pod install` 모두를 통과했으므로 현 단계에서 추가 코드 변경은 과잉임
  - 다음 실제 후속 작업은 새 코드 수정이 아니라 로컬 디스크 공간을 안정적으로 확보한 뒤 Xcode build를 rerun하여 baseline fallback `FBLPromises.framework` dyld crash가 여전히 현재 code blocker인지 다시 판정하는 것임
