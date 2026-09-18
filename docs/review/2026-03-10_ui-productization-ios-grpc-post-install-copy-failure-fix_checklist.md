Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS gRPC Post-Install Copy Failure Fix Checklist

## 진행 체크리스트

- [완료] 1. `post_install` copy failure의 최소 재현 조건과 제거 방향 확정
- [완료] 2. `post_install` copy 제거 또는 no-op guard 기반 좁은 수정 적용
- [완료] 3. `pod install` 및 legacy path materialization 재검증
- [완료] 4. iOS simulator build gate 재검증
- [완료] 5. findings/status/checklist 문서 동기화
- [완료] 6. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-grpc-post-install-copy-failure-fix_plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-post-install-copy-failure-fix_context.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-post-install-copy-failure-fix_checklist.md`
- 최소 재현 조건:
  - 현재 `ios/Podfile`은 `materialize_grpc_legacy_private_headers(installer)`를 `post_install`과 `post_integrate` 양쪽에서 호출함
  - manual `pod install`은 통과하고 `ios/Pods/Headers/Private/grpc` materialization도 성공함
  - 반면 `flutter build ios --debug --simulator --flavor prod -t tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`는 내부 `pod install`의 `post_install` 단계에서 실패함
  - 직접 오류는 `No such file or directory @ rb_sysopen - .../ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap`
  - stacktrace 기준 실패 지점은 `ios/Podfile`의 `FileUtils.cp(grpc_modulemap_source, File.join(grpc_headers_legacy, 'gRPC-Core.modulemap'))`
- 방향 판정:
  - 현재 blocker는 `legacy path가 영구적으로 복원되지 않는다`가 아니라 `post_install` 단계의 copy 자체가 build 경로에서 안전하지 않다`로 좁혀짐
  - manual `pod install`에서 `post_integrate`까지 간 뒤에는 materialization이 성공하므로, 실제 복원 책임을 `post_integrate` 쪽에 두는 것이 가장 좁은 수정 방향임
  - 따라서 다음 단계의 최소 수정 후보는 다음 둘 중 하나임
  - `post_install`에서 helper 호출 자체를 제거하고 `post_integrate`만 유지
  - `post_install`은 no-op guard만 두고 실제 copy는 `post_integrate`에서만 수행
- 범위 판단:
  - 이번 단계는 재현 조건과 수정 방향만 확정
  - 제품 코드, Pod 설정, build 재실행은 아직 하지 않음

## 2번 완료 반영

- 적용 수정:
  - `ios/Podfile`
  - `post_install`에서 `materialize_grpc_legacy_private_headers(installer)` 호출 제거
  - legacy path 복원은 `post_integrate`에서만 수행하도록 유지
- 수정 의도:
  - `flutter build` 경로에서 재현된 직접 실패 지점이 `post_install`의 `FileUtils.cp(...)`였으므로, 가장 좁은 해법은 그 시점의 copy 자체를 제거하는 것임
  - manual `pod install` 기준 materialization은 이미 `post_integrate`까지 가면 성공했기 때문에, 실제 복원 책임을 더 늦고 안정적인 hook로 제한
- 검증:
  - `ruby -c ios/Podfile` -> `Syntax OK`
  - 이번 단계는 `Podfile` 수정만 수행했고, 실제 `pod install`/build 결과는 의도적으로 3번에서 검증
- 범위 판단:
  - 이번 단계는 `post_install` copy 제거만 수행
  - legacy path materialization 성공 여부와 iOS build gate 회복 여부는 아직 확인하지 않음

## 3번 완료 반영

- 실행 근거:
  - `cd ios && pod install`
  - `ls -la ios/Pods/Headers/Private | rg 'grpc|gRPC-Core'`
  - `python3` 기준 symlink / source modulemap 존재 확인
- 재검증 결과:
  - `pod install`은 더 이상 `post_install` 단계에서 실패하지 않음
  - 대신 `Integrating client project` 이후 `post_integrate` hook에서 다시 실패함
  - 직접 오류는 동일하게 `No such file or directory @ rb_sysopen - .../ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap`
  - stacktrace 기준 실패 지점은 `ios/Podfile:52`, 즉 `materialize_grpc_legacy_private_headers`의 `FileUtils.cp(...)`
- 추가 확인:
  - 실패 직후에도 `ios/Pods/Headers/Private/grpc -> ios/Pods/Headers/Private/gRPC-Core/grpc` symlink는 존재함
  - `ios/Pods/Headers/Private/gRPC-Core/grpc`와 `ios/Pods/Target Support Files/gRPC-Core/gRPC-Core.modulemap`도 존재함
- 결론:
  - `post_install` 제거는 효과가 있었고, copy failure 재현 지점은 `post_integrate`로 이동함
  - 따라서 현재 문제는 `hook ordering`보다 `helper 내부 copy 방식` 자체가 안전하지 않다는 쪽으로 더 좁혀짐
  - 다음 단계는 build gate를 재검증하기보다, 우선 이 상태를 문서에 반영하고 후속 수정 범위를 `cp 제거 또는 copy-free materialization` 쪽으로 다시 고정해야 함

## 4번 완료 반영

- 실행 근거:
  - `flutter build ios --debug --simulator --flavor prod -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`
- 재검증 결과:
  - build는 내부 `pod install` 단계에서 즉시 차단됨
  - `post_install`은 통과하고, 실패 지점은 `post_integrate`로 동일하게 재현됨
  - 직접 오류는 `No such file or directory @ rb_sysopen - /Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap`
  - stacktrace 기준 실패 지점은 `ios/Podfile:52`, 즉 `materialize_grpc_legacy_private_headers`의 `FileUtils.cp(...)`
- 판정:
  - 현재 iOS simulator build gate의 first blocker는 `missing modulemap`이 아니라, `flutter build` 경로의 internal `pod install` `post_integrate` hook에서 재현되는 copy failure임
  - 따라서 다음 단계는 이 결과를 SSOT에 반영하고, 후속 수정 범위를 `cp 제거 또는 copy-free materialization` 쪽으로 다시 고정해야 함

## 5번 완료 반영

- 동기화 대상:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-post-install-copy-failure-fix_checklist.md`
- 반영 내용:
  - iOS open issue 표현을 `internal pod install post_install copy failure`에서 `internal pod install post_integrate copy failure`로 재고정
  - `post_install` 제거로 실패 지점이 이동했다는 중간 결과를 명시
  - refactor SSOT 문서들에 새 follow-up 문서 `2026-03-10_ui-productization-ios-grpc-post-install-copy-failure-fix_checklist.md` 연결을 추가
- 범위 판단:
  - 이번 단계는 문서 동기화만 수행
  - 코드/빌드 설정 추가 변경은 없음

## 6번 완료 반영

- 셀프체크 기준:
  - 누락 요구사항:
    - 체크리스트 1~5의 실행 근거, 실패 지점 이동, SSOT 동기화까지 모두 문서에 반영됨
    - 현재 open issue는 `internal pod install`의 `post_integrate` copy failure와 baseline fallback `FBLPromises` dyld crash로 일관되게 정리됨
  - 예외 처리/로직 위험:
    - persisted 코드 변경은 `ios/Podfile`의 `use_frameworks! :linkage => :static` 제거, `materialize_grpc_legacy_private_headers(installer)` helper 추가, `post_install` 호출 제거, `post_integrate` 유지, 그리고 그에 따른 `ios/Podfile.lock` checksum 변경으로 제한됨
    - `post_install` 제거로 실패 지점은 이동했지만, helper 내부 `FileUtils.cp(...)`는 여전히 `post_integrate`에서 실패하므로 현재 helper는 최종 해법으로는 불충분함
  - 보안 영향:
    - 네트워크, 권한, 인증, 비밀값 처리에는 영향 없음
  - 문서 일관성:
    - `refactor status`, `mobile QA findings`, `refactor checklist`, 현재 checklist가 같은 blocker 서술을 사용함
- 전문가 판단:
  - 이번 트랙의 실질 성과는 `post_install`이 first blocker였다는 가설을 검증해 제거했고, 실제 잔여 이슈를 `post_integrate`의 helper 내부 copy failure로 더 좁힌 점임
  - 반면 현재 helper는 symlink를 먼저 만든 뒤 같은 경로 아래로 `cp`를 수행하는 구조라, hook 시점과 무관하게 copy-free materialization으로 바꾸는 것이 더 타당함
  - 따라서 이 트랙은 `원인 축소 + 실패 지점 이동 확인 + 다음 범위 정의`까지는 완료됐고, 다음 유효 범위는 `FileUtils.cp 제거 또는 symlink-only materialization` 쪽으로 새 follow-up을 여는 것임
