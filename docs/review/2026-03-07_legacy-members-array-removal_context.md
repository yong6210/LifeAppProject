# 커뮤니티 챌린지 Legacy `members` Array 의존 제거 맥락 노트 (2026-03-07)

Status: Completed (Closed)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/community_challenges.md`
- `docs/review/2026-03-07_legacy-members-array-removal_plan.md`
- `docs/review/2026-03-07_legacy-members-array-removal_checklist.md`
- `lib/models/community_challenge.dart`
- `lib/features/community/community_repository.dart`
- `firebase/firestore.rules`
- `firebase/functions/src/index.ts`

## 배경
- Phase 1에서 members sub-collection 도입 후에도 루트 `members` 배열에 대한
  읽기/쓰기/shape 의존이 일부 남아 있었다.
- 목표는 챌린지 멤버 SSOT를 `challenges/{id}/members/{uid}` + `memberIds`로 고정하고,
  legacy 배열 의존을 제거해 정합성과 운영 복잡도를 낮추는 것이었다.

## 초기 확인 포인트 (실행 전)
1. 클라이언트 저장소/모델에서 legacy `members` read/write/fallback 경로 잔존
2. Firestore Rules의 `data.members is list` 강제
3. `onCommunityChallengeWrite`의 legacy 배열 기반 실시간 동기화
4. 테스트/문서가 legacy 가정을 일부 유지

## 실행 결과
1. 클라이언트
- `CommunityChallenge.toFirestore()`의 루트 `members` 직렬화 제거
- `CommunityChallenge.fromFirestore()`의 루트 `members` 읽기 제거
- `CommunityRepository` mutation 경로의 legacy `members` fallback 제거

2. 보안 규칙
- `hasChallengeShape`에서 legacy `members` 필수 조건 제거
- members sub-collection write를 owner/본인 + `memberIds` 정합성 기준으로 최소 권한화

3. Cloud Function
- `onCommunityChallengeWrite`의 legacy 배열 기반 live sync 제거
- 삭제 시 subcollection clear는 유지, legacy 배열 감지 시 warning 로그만 남김

4. 검증
- Flutter analyze/test, Functions build/test, Rules emulator test 통과
- 코드 검색 기준으로 모델/저장소 프로덕션 경로의 legacy root `members` 참조 제거 확인

## 운영 규칙 준수 결과
1. 선 계획 후 실행: 계획/맥락/체크리스트 문서 승인 후 순차 실행
2. 순차 실행: 체크리스트 항목을 1~7 순서로 단건 처리
3. 셀프 체크: 7번 단계에서 잔존 fallback 누락을 발견하고 즉시 코드/테스트/문서 보정

## 잔여 후속(운영 관찰)
- `onCommunityChallengeWrite` legacy-array warning 로그를 단기 관찰하고,
  경고 baseline이 0으로 유지되면 migration-only 운영 문서를 보관 트랙으로 이관한다.
