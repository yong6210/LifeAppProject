# Legacy `members` Array 제거 셀프체크 보고서 (2026-03-07)

Status: Completed
Scope: `docs/review/2026-03-07_legacy-members-array-removal_checklist.md` 7번

## 무엇을 발견했는가
1. 누락 요구사항
- 모델/저장소 프로덕션 경로에 legacy root `members` read fallback이 일부 남아 있었다.

2. 에러 처리
- fallback 제거 후 subcollection 미존재 상황에서 mutation 예외(`StateError`)가
  의도대로 유지되는지 회귀 확인이 필요했다.

3. 보안/로직 위험
- Rules/Functions의 최소 권한/정합성 정책은 유지되고 있었고, 이번 수정으로
  추가 취약점은 발견되지 않았다.

4. 맥락 노트 규칙 일관성
- 순차 실행/단계별 상태 갱신/승인 기반 진행 규칙 준수가 필요했다.

## 무엇을 수정했는가
1. 코드 수정
- `CommunityChallenge.fromFirestore`의 root `members` 읽기 제거
- `CommunityRepository._updateMembers`의 legacy mutation fallback 제거

2. 테스트 보강
- repository 테스트에
  `joinChallenge does not fallback to root members when subcollection is missing`
  케이스 추가
- model 테스트를 새 계약(루트 `members` 비사용) 기준으로 갱신

3. 문서 동기화
- `docs/community_challenges.md` 상태/우선순위/마이그레이션 노트 최신화
- context/plan/checklist 문서를 `Completed (Closed)` 상태로 정리

## 왜 그렇게 판단했는가
1. 누락된 요구사항이나 기능
- 트랙 목표가 legacy 의존 제거이므로 root `members` fallback 잔존은 완료 기준 미충족이다.

2. 에러 처리(예외 처리)
- fallback을 허용하지 않으면 비정상 데이터 상태를 조기에 실패시키는 것이 맞고,
  이를 테스트로 고정해야 회귀를 방지할 수 있다.

3. 보안/로직 위험
- Rules의 `memberIds` 정합성 + 권한 체크(owner/본인) 계약은 유지되어야 하며,
  legacy fallback 제거는 권한 범위를 넓히지 않는다.

4. 맥락 노트 규칙 준수
- 7번 단계에서 발견된 누락을 즉시 수정하고, 검증/문서/체크리스트를 같은 턴에서
  동기화해 추적 가능성을 확보했다.

## 검증 근거
- `flutter analyze lib/models/community_challenge.dart lib/features/community/community_repository.dart test/features/community/community_challenge_model_test.dart test/features/community/community_repository_test.dart test/providers/community_challenges_provider_test.dart`
- `flutter test test/features/community/community_challenge_model_test.dart test/features/community/community_repository_test.dart test/providers/community_challenges_provider_test.dart`
- `npm --prefix firebase/functions run build`
- `npm --prefix firebase/functions test -- --runInBand test/community_rewards.test.ts test/life_buddy_state.test.ts`
- `firebase emulators:exec --project demo-life-app-rules --only firestore "npm --prefix firebase/functions test -- --runInBand test/firestore_challenges.rules.test.ts test/firestore_community_rewards.rules.test.ts"`
- `rg -n "data\\['members'\\]" lib/models/community_challenge.dart lib/features/community/community_repository.dart` (미검출)
