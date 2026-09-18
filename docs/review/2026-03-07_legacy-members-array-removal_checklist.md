# 커뮤니티 챌린지 Legacy `members` Array 의존 제거 체크리스트 (2026-03-07)

Status: Completed (Closed)

- [완료] 1. 백필/모니터링 완료 증빙 확정 (제거 시작 게이트)
- [완료] 2. 모델 직렬화/역직렬화 계약 정리 (`CommunityChallenge`)
- [완료] 3. 저장소 쓰기 경로 전환 (`members` array write 제거)
- [완료] 4. 읽기 fallback 제거 (sub-collection only hydrate)
- [완료] 5. Firestore Rules/Cloud Function legacy 의존 정리
- [완료] 6. 테스트/분석/규칙 검증 실행 및 회귀 확인
- [완료] 7. 문서 동기화 + 셀프체크 보고서 정리

## 실행 원칙
- 한 번에 하나의 항목만 수행한다.
- 각 항목 완료 시 즉시 체크리스트 상태를 갱신한다.
- 다음 항목은 사용자 승인 후 진행한다.

## 1번 완료 반영
- 게이트 판정 문서 추가:
  `docs/review/2026-03-07_member-subcollection-backfill-gate.md`
- 판정 결과: `Not Passed (차단)`
- 근거:
  - 백필 배치 실행 로그/완료 보고 문서 미확인
  - 모니터링 윈도우 지표/기간/종료 판정 기록 미확인
  - 저장소 내 backfill 운영 runbook/스크립트 증빙 미확인
- 결정:
  - legacy `members` array 제거 구현(2~7번)은 게이트 해소 전 보류

## 1번 후속(게이트 해소 작업) 완료 반영
- 운영 실행 자산 추가:
  - `firebase/functions/src/ops/challenge_members_backfill.ts`
  - `firebase/functions/src/ops/challenge_members_monitor.ts`
- 실행 스크립트 연결:
  - `ops:challenge-members:backfill:dry-run`
  - `ops:challenge-members:backfill:apply`
  - `ops:challenge-members:monitor`
- 문서화:
  - 런북 `docs/review/2026-03-07_member-subcollection-backfill-runbook.md`
  - 증빙 템플릿 `docs/review/2026-03-07_member-subcollection-backfill-evidence.md`
- 초기 재판정 결과:
  - `Not Passed (Ops Pending)`
  - 사유: 운영 데이터 기준 백필/모니터링 실행 결과 미기록
- 검증:
  - `npm --prefix firebase/functions run build` 통과
  - `node firebase/functions/lib/ops/challenge_members_backfill.js --help` 통과
  - `node firebase/functions/lib/ops/challenge_members_monitor.js --help` 통과
  - `npm --prefix firebase/functions run lint -- src/ops/challenge_members_backfill.ts src/ops/challenge_members_monitor.ts`
    는 기존 eslint parser 설정 문제로 실패(신규 스크립트 자체 구문 오류는 아님)
- 운영 실행 시도:
  - `ops:challenge-members:backfill:dry-run` 실패
  - `ops:challenge-members:monitor` 실패
  - 공통 원인: `Could not load the default credentials` (ADC 미설정)
  - 상세 근거:
    `docs/review/2026-03-07_member-subcollection-backfill-evidence.md`
- 에뮬레이터 사전검증:
  - `firebase emulators:exec --project demo-life-app-rules --only firestore ...`
    로 `dry-run -> apply -> monitor` 전구간 실행 성공
  - 산출물:
    `docs/review/2026-03-07_member-subcollection-monitoring_report.emulator.md`
  - 판단:
    운영 인증만 확보되면 동일 절차를 실제 데이터에 적용 가능
- 운영 재실행(`life-app-dev`):
  - `dry-run/apply/monitor` 실데이터 실행 완료
  - 지표:
    `missingSubcollection=0`, `legacyOnly=0`,
    `memberIdsWithoutSubcollection=0`, `memberIdsMissing=0`
  - 증빙:
    `docs/review/2026-03-07_member-subcollection-backfill-evidence.md`
    `docs/review/2026-03-07_member-subcollection-backfill-gate.md`
  - 결론:
    `life-app-dev` 기준 게이트 통과
- 최종 재판정 결과:
  - `Passed (life-app-dev)`

## 2번 완료 반영
- 모델 계약 변경:
  - `CommunityChallenge.fromFirestore`에서 `memberIds`의 legacy `members` 파생 fallback 제거
  - `CommunityChallenge.toFirestore`에서 루트 `members` 배열 직렬화 제거
  - `memberIds` 정규화 함수(`trim/empty 제거/중복 제거`) 도입
- 테스트 갱신:
  - `memberIds` 필드 누락 시 빈 배열 유지 검증
  - `toFirestore`가 `members` 키를 내보내지 않고 `memberIds`만 직렬화하는지 검증
- 검증:
  - `flutter analyze lib/models/community_challenge.dart test/features/community/community_challenge_model_test.dart` 통과
  - `flutter test test/features/community/community_challenge_model_test.dart` 통과

## 3번 완료 반영
- 저장소 쓰기 경로 전환:
  - `CommunityRepository.createChallenge`가 루트 challenge 문서(`memberIds`) +
    `members` 서브컬렉션 시드 문서를 batch로 생성
  - `_updateMembers`가 루트 `members` array update를 제거하고
    `memberIds` + 서브컬렉션 문서 set/delete로만 갱신
  - mutation 대상 멤버 로드는 `memberIds -> subcollection` 기준으로 수행하고,
    한시적으로 legacy 루트 `members`를 mutation fallback으로만 사용
    (해당 fallback은 7번 셀프체크에서 최종 제거 완료)
- 테스트 갱신:
  - create 시 루트 `members` 미작성 + subcollection 멤버 스냅샷 생성 검증
  - join/leave/updateProgress가 subcollection/`memberIds`를 갱신하는지 검증
- 검증:
  - `flutter analyze lib/features/community/community_repository.dart test/features/community/community_repository_test.dart` 통과
  - `flutter test test/features/community/community_repository_test.dart` 통과

## 4번 완료 반영
- 읽기 fallback 제거:
  - `_hydrateWithSubcollectionMembers`가 subcollection 결과(빈 배열 포함)를
    항상 사용하도록 변경
  - subcollection 비어있을 때 legacy 루트 `members`로 되돌아가지 않음
  - `memberIds`는 기존 challenge 값 유지
- 테스트 갱신:
  - `does not fallback to root members when subcollection is empty` 케이스 추가
  - legacy 루트 `members`만 존재하고 subcollection이 비어 있는 문서에서
    조회 결과 `members`가 빈 배열인지 검증
- 검증:
  - `flutter analyze lib/features/community/community_repository.dart test/features/community/community_repository_test.dart` 통과
  - `flutter test test/features/community/community_repository_test.dart` 통과

## 5번 완료 반영
- Firestore Rules 정리:
  - `hasChallengeShape`에서 legacy `data.members is list` 강제 조건 제거
  - `/challenges/{challengeId}/members/{memberId}`에 대해
    `create/update/delete` 최소 권한 정책 추가
  - 멤버 문서 shape 검증(`id/displayName/focusMinutes/restMinutes/completed/premiumTier`) 추가
  - `getAfter()` 기반으로 challenge `memberIds`와 멤버 문서 ID 정합성 검증 추가
- Cloud Function 정리:
  - `onCommunityChallengeWrite`에서 legacy 루트 `members` 배열 기반
    실시간 subcollection sync 경로 제거
  - challenge 삭제 시 subcollection 정리(clear)만 유지
  - 루트 `members` 배열이 감지되면 경고 로그만 남기도록 축소
- 테스트 추가/갱신:
  - 신규 규칙 테스트 파일:
    `firebase/functions/test/firestore_challenges.rules.test.ts`
  - 검증 시나리오:
    - challenge create(legacy `members` 없이) 허용
    - owner 포함 규칙 위반 create 차단
    - owner의 멤버 스냅샷 쓰기 허용
    - 일반 멤버의 자기 문서만 쓰기 허용/타인 문서 쓰기 차단
    - leave 배치(`memberIds` 갱신 + 자기 멤버 문서 삭제) 허용
    - `memberIds` 불일치 멤버 문서 쓰기 차단
- 검증:
  - `npm --prefix firebase/functions run build` 통과
  - `firebase emulators:exec --project demo-life-app-rules --only firestore "npm --prefix firebase/functions test -- --runInBand test/firestore_challenges.rules.test.ts test/firestore_community_rewards.rules.test.ts"` 통과
  - `npm --prefix firebase/functions test -- --runInBand test/life_buddy_state.test.ts` 통과

## 6번 완료 반영
- Flutter 분석/테스트:
  - `test/providers/community_challenges_provider_test.dart`의
    `prefer_const_literals_to_create_immutables`(`members: []`) lint를
    `members: const []`로 수정
  - `flutter analyze lib/models/community_challenge.dart lib/features/community/community_repository.dart test/features/community/community_challenge_model_test.dart test/features/community/community_repository_test.dart test/providers/community_challenges_provider_test.dart` 통과
  - `flutter test test/features/community/community_challenge_model_test.dart test/features/community/community_repository_test.dart test/providers/community_challenges_provider_test.dart` 통과
- Functions 빌드/단위 테스트:
  - `npm --prefix firebase/functions run build` 통과
  - `npm --prefix firebase/functions test -- --runInBand test/community_rewards.test.ts test/life_buddy_state.test.ts` 통과
- Rules 에뮬레이터 검증:
  - `firebase emulators:exec --project demo-life-app-rules --only firestore "npm --prefix firebase/functions test -- --runInBand test/firestore_challenges.rules.test.ts test/firestore_community_rewards.rules.test.ts"` 통과
- 정합성 검색:
  - `firestore.rules`에서 `data.members is list` 강제 조건 미검출 확인
  - `onCommunityChallengeWrite` 실시간 legacy sync 경로 제거 확인(삭제 시 clear + legacy 감지 경고만 유지)
  - 7번 셀프체크 이전 발견사항:
    모델/저장소에 legacy 루트 `members` 읽기 fallback 경로가 일부 남아 있음

## 7번 완료 반영
- 문서 동기화:
  - `docs/community_challenges.md` 상태 스냅샷/다음 우선순위/마이그레이션 노트를
    최종 구현 상태와 일치하도록 갱신
  - `docs/review/2026-03-07_legacy-members-array-removal_context.md`
    상태를 `Completed (Closed)`로 전환하고 실행 결과 중심으로 재정리
  - `docs/review/2026-03-07_legacy-members-array-removal_plan.md`
    상태를 `Completed (Closed)`로 전환하고 최종 DoD 결과 반영
  - 셀프체크 상세 보고서 추가:
    `docs/review/2026-03-07_legacy-members-array-removal_self-check-report.md`
- 셀프체크(엄격 검수)와 즉시 수정:
  - 누락 요구사항 점검 결과:
    모델/저장소에 남아 있던 legacy root `members` read fallback을 누락으로 판정
  - 즉시 수정:
    - `CommunityChallenge.fromFirestore`의 root `members` 읽기 제거
    - `CommunityRepository._updateMembers`의 legacy mutation fallback 제거
    - 관련 테스트 갱신 및 "subcollection 미존재 시 fallback 금지" 케이스 추가
  - 검증:
    - `flutter analyze ...community_challenge_model_test.dart ...community_repository_test.dart ...community_challenges_provider_test.dart` 통과
    - `flutter test test/features/community/community_challenge_model_test.dart test/features/community/community_repository_test.dart test/providers/community_challenges_provider_test.dart` 통과
    - `npm --prefix firebase/functions run build` 통과
    - `npm --prefix firebase/functions test -- --runInBand test/community_rewards.test.ts test/life_buddy_state.test.ts` 통과
    - `firebase emulators:exec --project demo-life-app-rules --only firestore "npm --prefix firebase/functions test -- --runInBand test/firestore_challenges.rules.test.ts test/firestore_community_rewards.rules.test.ts"` 통과
    - `rg -n "data\\['members'\\]" lib/models/community_challenge.dart lib/features/community/community_repository.dart` 미검출
- 셀프체크 결론:
  - 누락 요구사항: 해소
  - 에러 처리: 기존 예외 경로 + 테스트 유지
  - 보안/로직 위험: Rules 최소 권한 정책과 정합성 검증 유지
  - 맥락 노트 규칙 준수: 순차 실행/승인 기반 진행/항목별 상태 갱신 준수

## 다음 작업(승인 후)
- 이 트랙은 종료되었으며, 다음 우선순위는 `docs/community_challenges.md`의
  `Next Priority` 항목을 따른다.
