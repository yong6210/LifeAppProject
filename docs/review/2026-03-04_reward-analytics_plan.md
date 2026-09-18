# 커뮤니티 보상 Analytics 이벤트 계획서 (2026-03-04)

Status: Completed
Owner: Engineering
Last Updated: 2026-03-04
Related:
- `docs/community_challenges.md`
- `lib/services/analytics/analytics_service.dart`
- `lib/services/analytics/life_buddy_analytics.dart`
- `lib/services/engagement/engagement_store.dart`
- `lib/features/community/widgets/community_engagement_card.dart`

## 목표
- 커뮤니티 보상 퍼널(일일 퀘스트 수령, 보상 리딤 성공/실패)을 정량 추적한다.
- 서버 검증 전환 이후 실제 사용자 행동/실패 원인을 이벤트로 확인 가능하게 만든다.
- 개인식별정보 없이(PII-free) 운영/기획 의사결정에 필요한 최소 신호만 수집한다.

## 범위
### 포함
- 커뮤니티 보상 전용 analytics 헬퍼 추가
- 보상 액션 성공/실패 이벤트 정의 및 호출 경로 연결
- 에러 코드 정규화(실패 원인 분류)
- 테스트(이벤트 발생/파라미터 검증)
- 문서/체크리스트 업데이트

### 제외
- BI 대시보드 구축 자체
- 신규 보상 정책 추가
- 기존 Life Buddy 이벤트 스키마 변경

## 이벤트 계약(v1 확정)

공통 규칙:
- 이벤트명/파라미터 키는 `snake_case` 고정
- `source`는 `remote` | `local`만 허용
- `error_code`는 화이트리스트만 허용:
  `failed-precondition`, `not-found`, `unauthenticated`,
  `permission-denied`, `resource-exhausted`, `invalid-argument`,
  `internal`, `unknown`
- 실패 이벤트에는 free-form 오류 메시지/stack/식별자(UID 등) 저장 금지

### 1) Daily Quest
- `community_reward_daily_claim_success`
  - `source`: `remote` | `local`
  - `coins_balance`: int
  - `streak_days`: int
  - `total_days`: int
  - `routine_boost_passes`: int
  - `pass_granted`: bool
- `community_reward_daily_claim_failed`
  - `source`: `remote` | `local`
  - `error_code`: string (화이트리스트 코드)

### 2) Reward Redeem
- `community_reward_redeem_success`
  - `reward_id`: `music_pack` | `routine_boost_7d`
  - `source`: `remote` | `local`
  - `coins_balance`: int
  - `routine_boost_passes`: int
  - `music_unlocked`: bool
  - `routine_boost_active`: bool
- `community_reward_redeem_failed`
  - `reward_id`: `music_pack` | `routine_boost_7d`
  - `source`: `remote` | `local`
  - `error_code`: string (화이트리스트 코드)

## 구현 설계

### A. Analytics helper
- 신규 파일: `lib/services/analytics/community_reward_analytics.dart`
- 역할:
  - 이벤트 이름/파라미터 스키마 중앙화
  - 실패 코드 정규화 헬퍼 제공
  - `AnalyticsService.logEvent` 호출 캡슐화

### B. Instrumentation 경로
- `lib/services/engagement/engagement_store.dart`
  - `completeDailyQuest()`: 성공/실패 이벤트
  - `redeemMusicPack()`: 성공/실패 이벤트
  - `redeemRoutineBoostWeek()`: 성공/실패 이벤트
- 원칙:
  - UI 레이어가 아니라 상태 전이 레이어(Store)에서 1회만 로깅
  - 성공 이벤트는 상태 반영이 끝난 뒤 기록
  - 실패 이벤트는 사용자 노출 메시지 대신 정규화 코드만 기록

### C. 에러 코드 정규화
- 우선 매핑:
  - `failed-precondition`, `not-found`, `unauthenticated`, `permission-denied`,
    `resource-exhausted`, `invalid-argument`, `internal`, `unknown`
- 함수 예외 외 일반 예외는 `unknown`으로 통일

## 테스트 전략
- 단위 테스트:
  - 신규: `test/services/analytics/community_reward_analytics_test.dart`
  - 목표: 이벤트명/파라미터 스키마, 에러 정규화 검증
- 회귀 테스트:
  - `test/services/engagement/engagement_store_test.dart`에
    로컬 경로 이벤트 발생 검증 케이스 추가
  - 필요 시 `AnalyticsService.setTestObserver` 활용

## 완료 기준(DoD)
- 커뮤니티 보상 핵심 액션(수령/리딤)의 성공/실패 이벤트가 모두 기록된다.
- 이벤트에는 PII가 포함되지 않는다.
- 테스트가 통과하고 문서(`community_challenges.md`, 체크리스트, 로그)가 최신 상태다.

## 승인 게이트
- 이 문서는 설계안이다.
- **승인 전에는 코드 구현/테스트 실행 단계로 진행하지 않는다.**
