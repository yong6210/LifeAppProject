# 서버측 보상 검증 계획서 (2026-03-04)

Status: Active
Owner: Engineering
Last Updated: 2026-03-04
Related:
- `docs/community_challenges.md`
- `docs/review/2026-03-04_server-reward-validation_context.md`
- `docs/review/2026-03-04_server-reward-validation_checklist.md`

## 목표
- 커뮤니티 보상(코인 적립/차감, 루틴 부스트 패스 지급/소모, 보상 언락)을 서버 기준으로만 확정한다.
- Cloud Function + Firestore Rules 경계를 명시해 구현 시 해석 차이를 없앤다.
- 기존 정책(일일 +15, 45일마다 패스 +1, 루틴 부스트 7일)을 서버에서 강제한다.

## 범위
### 포함
- 서버 스키마(상태/이벤트/멱등성 키 저장) 설계
- Callable Function 계약(입력/출력/오류/멱등성) 정의
- Firestore Rules 변경안(직접 쓰기 차단) 정의
- 테스트 전략(함수/규칙/회귀) 정의

### 제외
- 신규 보상 종류 추가
- Analytics 이벤트 구현
- 챌린지 멤버 서브컬렉션 마이그레이션 구현

## 아키텍처 원칙
- 클라이언트는 "의도"만 전송하고 계산/검증/최종 반영은 서버에서 수행한다.
- 모든 상태 전이는 트랜잭션으로 처리한다.
- 모든 변경 요청은 멱등성 키를 사용해 중복 반영을 방지한다.
- 커뮤니티 보상 entitlement와 앱 Premium entitlement(`RevenueCat`)는 분리 유지한다.

## 서버 데이터 모델(안)

### 1) 상태 문서
- 경로: `users/{uid}/community_rewards/state`
- 필드
  - `coins: int >= 0`
  - `streakDays: int >= 0`
  - `totalCompletedDays: int >= 0`
  - `routineBoostPasses: int >= 0`
  - `routineBoostActiveUntil: timestamp | null`
  - `musicUnlocked: bool`
  - `lastQuestDateKey: int` (서버 기준 날짜 키)
  - `updatedAt: serverTimestamp`
  - `schemaVersion: int`

### 2) 이벤트 로그
- 경로: `users/{uid}/community_rewards/events/{eventId}`
- 필드
  - `type` (`quest_claimed`, `music_unlocked`, `routine_boost_activated` 등)
  - `delta` (코인/패스 변화량)
  - `createdAt`
  - `idempotencyKey`
  - `meta` (디버그/분석용 최소 정보)

### 3) 멱등성 키 문서
- 경로: `users/{uid}/community_rewards/operations/{idempotencyKey}`
- 필드
  - `operationType`
  - `requestHash`
  - `resultSnapshot`
  - `createdAt`

## Cloud Function 계약(안)

### 1) `communityClaimDailyQuest`
- 요청: `{ idempotencyKey: string }`
- 성공 응답:
  - `ok: true`
  - `reward: { coinsGranted: 15, passGranted: 0|1 }`
  - `state: { coins, streakDays, totalCompletedDays, routineBoostPasses }`
- 오류 코드:
  - `unauthenticated`
  - `invalid-argument`
  - `failed-precondition` (이미 당일 보상 수령)
  - `internal`

### 2) `communityRedeemReward`
- 요청: `{ idempotencyKey: string, rewardId: "music_pack" | "routine_boost_7d" }`
- 성공 응답:
  - `ok: true`
  - `applied: { coinsSpent, passesSpent, routineBoostActiveUntil, musicUnlocked }`
  - `state: { coins, routineBoostPasses, routineBoostActiveUntil, musicUnlocked }`
- 정책:
  - `music_pack`: 코인 200 필요, 최초 1회 언락
  - `routine_boost_7d`: 패스 1개 필요, 활성 만료 시각 연장(중복 사용 가능)
- 오류 코드:
  - `failed-precondition` (코인/패스 부족, 이미 언락된 아이템)
  - `not-found` (지원하지 않는 `rewardId`)
  - 기타 공통 코드 동일

## Firestore Rules 변경안(안)
- `users/{userId}/community_rewards/{document=**}`
  - `read`: 본인만 허용
  - `write`: 클라이언트 전면 차단(`false`)
- 기존 `users/{userId}` 광범위 권한에서 보상 하위 경로는 명시적으로 차단한다.
- 함수 서비스 계정 쓰기는 Admin SDK로 수행하므로 Rules 영향 없음(클라이언트 차단 목적).

## 클라이언트 전환 전략
1. `CommunityRewardRemoteService` 추가, callable 기반 API 연결
2. `engagement_store`/`reward_store` 직접 쓰기를 원격 호출로 대체
3. 구버전 하위호환 기간에는 "읽기 fallback"만 유지하고 "쓰기 fallback"은 프로덕션에서 비활성화
4. 안정화 후 로컬 레거시 키(`reward_premium_until` 등) 정리

## 테스트 전략
- 함수 유닛 테스트
  - 정책 상수 강제(+15, 45일, 7일)
  - 멱등성 키 재호출 시 동일 결과 보장
  - 경합 시 중복 지급 없음
- Rules 에뮬레이터 테스트
  - 클라이언트가 `community_rewards` 하위 경로 write 시 거부되는지 검증
  - 본인 read/타인 read 경계 검증
- 회귀 테스트
  - 기존 `engagement_store`, `reward_store`, 커뮤니티 위젯 플로우 영향 확인

## 리스크 및 대응
- 리스크: 기존 Life Buddy 보상(+20)과 커뮤니티 보상(+15) 혼동
  - 대응: 함수 이름/경로를 커뮤니티 전용으로 분리, 문서에 상수 명시
- 리스크: 하위호환 필드명(`premiumWeekPasses`) 혼선
  - 대응: 서버 응답은 표준명(`routineBoostPasses`)만 사용하고 앱에서 매핑

## 완료 기준(DoD)
- 구현자가 바로 개발 가능한 수준의 계약/스키마/룰 문서가 존재한다.
- 중복 요청/직접 조작/경합 업데이트 방어가 문서에 명시되어 있다.
- `docs/community_challenges.md`와 체크리스트가 동일 상태를 가리킨다.
