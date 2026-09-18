Status: Active
Owner: Engineering / Design
Last Updated: 2026-03-10

# UI Productization iOS gRPC Modulemap Persistence Fix Checklist

## 진행 체크리스트

- [완료] 1. `post_install grpc shim` 미반영 원인 식별
- [완료] 2. persistent 경로 수정 전략 확정 및 좁은 수정 적용
- [완료] 3. `pod install` 후 legacy path/materialization 재검증
- [완료] 4. iOS simulator build gate 재검증
- [완료] 5. findings/status/checklist 문서 동기화
- [완료] 6. 셀프체크 및 전문가 리뷰 형식 보고서 작성

## 1번 완료 반영

- 문서 고정:
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-persistence-fix_plan.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-persistence-fix_context.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-persistence-fix_checklist.md`
- 현재 `Podfile` hook 확인:
  - `grpc_modulemap_source = Target Support Files/gRPC-Core/gRPC-Core.modulemap`
  - `grpc_headers_target = Headers/Private/gRPC-Core/grpc`
  - `grpc_headers_legacy = Headers/Private/grpc`
  - hook는 `File.exist?(grpc_modulemap_source) && File.directory?(grpc_headers_target)` 조건이 참일 때만 legacy path를 생성함
- CocoaPods 실행 순서 확인:
  - `Installer#run_podfile_post_install_hooks`는 project 저장 전 단계에서 실행됨
  - `post_integrate`는 user project 저장 이후에 별도 실행됨
- generated source와 기대 경로 확인:
  - `TargetInstaller#create_module_map` / `PodTargetInstaller#create_module_map`는 support files 아래 modulemap을 생성하고 `MODULEMAP_FILE`을 target build settings에 연결함
  - `Pods.xcodeproj/project.pbxproj`의 `gRPC-Core` target build settings는 여전히 `MODULEMAP_FILE = Headers/Private/grpc/gRPC-Core.modulemap`를 직접 가리킴
- 현재 파일 시스템 확인:
  - `ios/Pods/Headers/Private/gRPC-Core/grpc`는 존재함
  - `ios/Pods/Target Support Files/gRPC-Core/gRPC-Core.modulemap`도 존재함
  - 그러나 `ios/Pods/Headers/Private/grpc`는 존재하지 않음
- 원인 판정:
  - 현재 shim이 실패한 직접 원인은 `legacy path 생성 로직이 post_install 시점의 조건부 no-op에 묶여 있다`는 점임
  - `grpc_modulemap_source`는 이미 존재하지만, hook 시점에 `grpc_headers_target` materialization이 보장되지 않아 `File.directory?(grpc_headers_target)` 분기에서 빠져나간 것으로 보는 것이 가장 일관됨
  - 따라서 다음 단계는 `post_install`을 유지한 채 수동 경로 가정만 늘리는 것이 아니라, `post_integrate` 같은 더 늦은 시점으로 옮기거나 target path를 직접 materialize 하는 persistent 전략을 택해야 함

## 2번 완료 반영

- 적용 수정:
  - `ios/Podfile`
  - legacy path 복원 로직을 `materialize_grpc_legacy_private_headers(installer)` helper로 분리
  - 기존 `post_install`에서 helper를 호출하도록 정리
  - 새 `post_integrate` hook를 추가해 user project integration 이후에도 같은 helper를 한 번 더 실행하도록 변경
- 수정 의도:
  - `post_install` 시점에 target path가 아직 준비되지 않아 no-op 되는 경우를 피하기 위해, 더 늦은 `post_integrate` 시점에서도 legacy path 복원을 재시도
  - 로직 중복을 줄여 이후 `pod install` 결과를 한 함수 기준으로 검증 가능하게 만듦
- 검증:
  - `ruby -c ios/Podfile` -> `Syntax OK`
  - 이번 단계는 `Podfile` 수정만 수행했고, 실제 `pod install`/build 복구 여부는 의도적으로 3번에서 검증
- 범위 판단:
  - 이번 단계는 persistent strategy 적용만 수행
  - `Pods` 산출물 재생성, legacy path materialization, iOS build 결과 확인은 아직 하지 않음

## 3번 완료 반영

- 실행 근거:
  - `cd ios && pod install`
  - `ls -la ios/Pods/Headers/Private/grpc`
  - `python3` 기준 symlink / modulemap 존재 확인
  - `ls -la ios/Pods/Headers/Private/gRPC-Core/grpc`
- 재검증 결과:
  - `pod install`은 정상 완료됨
  - `ios/Pods/Headers/Private/grpc`가 실제로 생성됐고, `ios/Pods/Headers/Private/gRPC-Core/grpc`를 가리키는 symlink 상태임
  - `ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap`도 실제로 존재하며, resolve 결과 `ios/Pods/Headers/Private/gRPC-Core/grpc/gRPC-Core.modulemap`로 연결됨
  - target headers 아래의 `gRPC-Core.modulemap` 파일 timestamp는 이번 rerun 시점으로 갱신돼 legacy path materialization이 현재 전략으로 동작하는 것을 확인함
- 결론:
  - `post_integrate`를 포함한 새 helper 기반 전략은 `pod install` 이후 expected legacy path를 실제로 복원함
  - 따라서 다음 단계는 build gate가 실제로 열리는지 iOS simulator build에서 확인하면 됨

## 4번 완료 반영

- 실행 근거:
  - `flutter build ios --debug --simulator --flavor prod -t /Users/yumin/development/Flutter_Project/life_app/tool/ios_tier1_visual_qa_app.dart --dart-define=FLAVOR=prod`
- 재검증 결과:
  - `gRPC-Core.modulemap not found` 형태의 기존 Xcode build 오류까지는 더 이상 가지 않음
  - 대신 `flutter build`가 내부에서 다시 수행한 `pod install` 단계에서 `post_install` hook가 실패하며 build가 중단됨
  - 직접 오류는 `No such file or directory @ rb_sysopen - /Users/yumin/development/Flutter_Project/life_app/ios/Pods/Headers/Private/grpc/gRPC-Core.modulemap`
  - stacktrace 기준 실패 지점은 `ios/Podfile:52`, 즉 `materialize_grpc_legacy_private_headers`의 `FileUtils.cp(...)`
- 추가 확인:
  - 실패 직후 파일 시스템에는 `ios/Pods/Headers/Private/grpc -> ios/Pods/Headers/Private/gRPC-Core/grpc` symlink가 존재함
  - `ios/Pods/Headers/Private/gRPC-Core/grpc`와 `ios/Pods/Target Support Files/gRPC-Core/gRPC-Core.modulemap`도 존재함
- 판정:
  - 현재 build gate의 blocker는 더 이상 `missing legacy path` 자체가 아니라, `post_install` 시점의 legacy path copy가 `flutter build` 경로에서 비결정적으로 실패하는 Podfile hook 오류임
  - 따라서 다음 단계는 이 결과를 SSOT에 반영하고, 후속 수정 범위를 `post_install copy failure vs post_integrate-only materialization` 쪽으로 다시 고정해야 함

## 5번 완료 반영

- 동기화 대상:
  - `docs/review/2026-03-10_ui-productization-refactor_status.md`
  - `docs/review/2026-03-10_ui-productization-refactor_mobile-qa-findings.md`
  - `docs/review/2026-03-10_ui-productization-refactor_checklist.md`
  - `docs/review/2026-03-10_ui-productization-ios-grpc-modulemap-persistence-fix_checklist.md`
- 반영 내용:
  - iOS open issue 표현을 `missing gRPC modulemap` 단일 blocker에서 `manual pod install에서는 legacy path materialize 성공, flutter build 경로의 internal pod install에서는 post_install copy failure로 차단` 구조로 재고정
  - baseline fallback `FBLPromises` dyld crash는 후행 blocker로 유지
  - refactor SSOT 문서들에 새 follow-up 문서 `2026-03-10_ui-productization-ios-grpc-modulemap-persistence-fix_checklist.md` 연결을 추가
- 범위 판단:
  - 이번 단계는 문서 동기화만 수행
  - 코드/빌드 설정 추가 변경은 없음

## 6번 완료 반영

- 셀프체크 기준:
  - 누락 요구사항:
    - 체크리스트 1~5의 실행 근거, 중간 성공, 새 blocker, SSOT 동기화까지 모두 문서에 반영됨
    - 현재 open issue는 `flutter build` 경로의 internal `pod install` `post_install` copy failure와 baseline fallback `FBLPromises` dyld crash로 일관되게 정리됨
  - 예외 처리/로직 위험:
    - persisted 코드 변경은 `ios/Podfile`의 `use_frameworks! :linkage => :static` 제거, `materialize_grpc_legacy_private_headers(installer)` helper 추가, `post_integrate` hook 추가, 그리고 그에 따른 `ios/Podfile.lock` checksum 변경으로 제한됨
    - manual `pod install`에서는 legacy path materialization이 성공하지만, `flutter build` 경로에서는 `post_install`의 `FileUtils.cp(...)`가 여전히 실패하므로 현재 helper는 최종 해법으로는 불충분함
  - 보안 영향:
    - 네트워크, 권한, 인증, 비밀값 처리에는 영향 없음
  - 문서 일관성:
    - `refactor status`, `mobile QA findings`, `refactor checklist`, 현재 checklist가 같은 blocker 서술을 사용함
- 전문가 판단:
  - 이번 트랙의 실질 성과는 `missing modulemap` 상태를 `manual pod install에서는 복원 가능` 수준까지 끌어올리고, 실제 잔여 이슈를 `flutter build` 경로의 internal `pod install` hook failure로 더 좁힌 점임
  - 반면 현재 helper는 `post_install`과 `post_integrate`를 함께 둔 상태라, build path에서의 hook ordering 차이를 안전하게 흡수하지 못하고 있음
  - 따라서 이 트랙은 `원인 축소 + 부분 복구 + 새 blocker 정의`까지는 완료됐고, 다음 유효 범위는 `post_install copy 제거 또는 post_integrate-only materialization` 쪽으로 새 follow-up을 여는 것임
