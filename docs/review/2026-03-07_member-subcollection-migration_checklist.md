# 챌린지 멤버 서브컬렉션 전환 체크리스트 (2026-03-07)

Status: Completed (Phase 1)

- [완료] 1. 서브컬렉션 전환 범위/호환성 기준 확정
- [완료] 2. 서버 동기화 경로 추가 (`onCommunityChallengeWrite`)
- [완료] 3. 클라이언트 읽기 경로 전환 (sub-collection 우선, legacy fallback)
- [완료] 4. Firestore Rules/Index 업데이트
- [완료] 5. 단위/회귀 테스트 보강
- [완료] 6. 빌드/테스트 검증
- [완료] 7. 문서 상태 업데이트

## 적용 요약
- Cloud Function:
  - `challenges/{challengeId}` write 시 `members` 배열을
    `challenges/{challengeId}/members/{memberId}`로 동기화
  - 중복 ID 정규화/invalid member 제거/삭제된 멤버 정리
- Repository:
  - 챌린지 조회 시 members sub-collection 스냅샷이 있으면 우선 사용
  - 없으면 기존 `members` 배열 fallback 유지
- Rules/Index:
  - `/challenges/{id}/members/{memberId}` read 허용(챌린지 read 가능 사용자)
  - members 서브컬렉션 write는 클라이언트 차단
  - `memberIds(CONTAINS) + ownerId` 인덱스 추가

## 검증 근거
- `npm --prefix firebase/functions run build`
- `npm --prefix firebase/functions test -- --runInBand test/community_rewards.test.ts test/life_buddy_state.test.ts`
- `dart analyze lib/features/community/community_repository.dart test/features/community/community_repository_test.dart`
- `flutter test test/features/community/community_repository_test.dart test/features/community/community_challenge_model_test.dart test/providers/community_challenges_provider_test.dart`

## 잔여 작업(Phase 2)
1. 기존 데이터 백필 배치(legacy `members` only 문서 대상)
2. 모니터링 윈도우 후 legacy array 의존 제거
3. 멤버 조인/탈퇴 권한 모델 재검토(규칙 정밀화)
