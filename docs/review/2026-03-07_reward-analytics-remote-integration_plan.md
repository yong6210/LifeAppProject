# 커뮤니티 보상 Analytics 원격 경로 통합 테스트 강화 계획서 (2026-03-07)

Status: Draft (Waiting Approval)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/community_challenges.md`
- `docs/review/2026-03-04_reward-analytics_checklist.md`
- `lib/services/engagement/engagement_store.dart`
- `lib/services/analytics/community_reward_analytics.dart`
- `test/services/engagement/engagement_store_test.dart`
- `test/services/engagement/reward_rollout_guardrails_test.dart`

## 목표
- 원격 보상 실행 경로에서 analytics 이벤트가 의도한 스키마로 정확히 기록되는지 통합 수준에서 검증한다.
- 기존 로컬 경로 중심 검증의 공백(원격 성공/실패/예외)을 테스트로 보강한다.
- rollout guardrails 도입 이후에도 `source=remote` 이벤트 일관성이 유지되는지 확인한다.

## 범위
### 포함
- `EngagementStore` 원격 경로의 analytics 검증 테스트 추가
- 성공/실패 이벤트 발생 횟수 및 핵심 파라미터(`source`, `reward_id`, `error_code`) 검증
- 원격 실패 코드(`failed-precondition`, 일반 예외) 정규화 결과 검증
- 테스트 실행/분석 및 문서 동기화

### 제외
- 이벤트 스키마 신규 설계(계약 v1 유지)
- Cloud Function 계약/서버 로직 변경
- 보상 정책 수치 변경(+15, 45일, 7일)

## 검증 대상 시나리오
1. Daily claim (remote)
- 원격 성공 시 `community_reward_daily_claim_success` 1회 기록
- 원격 `failed-precondition` 시 `community_reward_daily_claim_failed` 기록 및 예외 미전파 경로 검증
- 원격 일반 예외 시 실패 이벤트 기록 후 예외 전파 검증

2. Redeem music pack (remote)
- 원격 성공 시 `community_reward_redeem_success` + `reward_id=music_pack` 검증
- 원격 선행조건 실패 시 `community_reward_redeem_failed` + `error_code=failed-precondition` 검증

3. Redeem routine boost (remote)
- 원격 성공 시 `community_reward_redeem_success` + `reward_id=routine_boost_7d` 검증
- 원격 선행조건 실패 시 실패 이벤트 기록 검증

## 테스트 계약 (v1 확정)
### 공통 fixture 계약
- 인증 상태: `signedIn=true`
- 실행 모드 강제: `community_rewards_remote_enabled=true`
- fallback 플래그: `community_rewards_local_fallback_enabled=false`
- analytics 수집: `AnalyticsService.setTestObserver` 사용
- fake remote service는 시나리오별로 반환/예외를 명시 설정

### 케이스 매트릭스 (고정)
1. `RC_DAILY_SUCCESS`
- 동작: `completeDailyQuest()` 원격 성공
- 기대: `community_reward_daily_claim_success` 1회
- 핵심 검증: `source=remote`, `coins_balance/streak_days/total_days` 반영

2. `RC_DAILY_PRECONDITION`
- 동작: `claimDailyQuest`에서 `failed-precondition`
- 기대: `community_reward_daily_claim_failed` 1회, 함수는 예외 미전파(return)
- 핵심 검증: `error_code=failed-precondition`, `source=remote`

3. `RC_DAILY_EXCEPTION`
- 동작: `claimDailyQuest`에서 일반 예외
- 기대: `community_reward_daily_claim_failed` 1회 후 예외 전파
- 핵심 검증: `error_code=unknown`, `source=remote`

4. `RC_REDEEM_MUSIC_SUCCESS`
- 동작: `redeemMusicPack()` 원격 성공
- 기대: `community_reward_redeem_success` 1회
- 핵심 검증: `reward_id=music_pack`, `source=remote`

5. `RC_REDEEM_MUSIC_PRECONDITION`
- 동작: `redeemMusicPack()` 원격 선행조건 실패
- 기대: `community_reward_redeem_failed` 1회, 반환값 `false`
- 핵심 검증: `reward_id=music_pack`, `error_code=failed-precondition`

6. `RC_REDEEM_BOOST_SUCCESS`
- 동작: `redeemRoutineBoostWeek()` 원격 성공
- 기대: `community_reward_redeem_success` 1회
- 핵심 검증: `reward_id=routine_boost_7d`, `source=remote`

7. `RC_REDEEM_BOOST_PRECONDITION`
- 동작: `redeemRoutineBoostWeek()` 원격 선행조건 실패
- 기대: `community_reward_redeem_failed` 1회
- 핵심 검증: `reward_id=routine_boost_7d`, `error_code=failed-precondition`

### 명시적 제외 (v1 범위 밖)
- `blocked` 경로(`unavailable`)의 analytics 검증 강화:
  - 본 트랙에서는 제외(이미 guardrails 트랙에서 경로 판정/차단 검증 완료)
  - 필요 시 화이트리스트 확장 포함 별도 트랙으로 분리

## 구현 설계
### A. 테스트 구조
- 테스트 파일: 신규 `test/services/engagement/engagement_store_remote_analytics_test.dart` (또는 기존 파일 확장)
- 공통 fixture:
  - `MockFirebaseAuth(signedIn: true)` override
  - `remoteConfigProvider`를 `remote_enabled=true`로 override
  - 스크립터블 fake `CommunityRewardRemoteService` 사용
  - `AnalyticsService.setTestObserver`로 이벤트 캡처

### B. 핵심 assertion
- 이벤트명 단위 수량(assert count) 고정
- `source == remote` 강제 검증
- 실패 케이스 `error_code` 정규화 검증
- 성공 이벤트에서 잔액/패스/상태 플래그 최소 필드 검증

### C. 회귀 안전장치
- 기존 로컬 경로 테스트는 유지
- rollout guardrails 테스트와 중복 최소화(역할 분리):
  - guardrails 테스트: 경로 판정/차단
  - 본 테스트: 원격 경로 analytics 품질

## 테스트 전략
- 단위+통합 성격 테스트:
  - `engagement_store` + fake remote service + analytics observer 조합
- 실행:
  - 대상 테스트 파일
  - 관련 분석(`engagement_store`, analytics helper, 신규 테스트 파일)

## 완료 기준(DoD)
- 원격 경로 핵심 액션 3종(daily claim/music/routine)의 성공/실패 analytics 검증 케이스가 존재
- 테스트/분석이 통과하고 결과가 체크리스트 및 리뷰 로그에 기록
- `community_challenges.md` Next Priority 반영이 최신화

## 승인 게이트
- 이 문서는 구현 전 설계 문서다.
- **승인 전에는 코드 구현/테스트 실행 단계로 진행하지 않는다.**
