# 커뮤니티 보상 Analytics 원격 경로 통합 테스트 강화 체크리스트 (2026-03-07)

Status: Completed (Closed)

- [완료] 1. 원격 경로 테스트 계약 확정 (케이스/검증 포인트 고정)
- [완료] 2. 테스트 fixture 정리 (auth/remote config/fake remote/observer)
- [완료] 3. daily claim 원격 성공/실패 analytics 통합 테스트 추가
- [완료] 4. redeem(music/routine) 원격 성공/실패 analytics 통합 테스트 추가
- [완료] 5. 테스트/분석 실행 및 결과 정리
- [완료] 6. 문서 동기화 (`community_challenges.md` + review 로그)
- [완료] 7. 셀프체크 보고 (누락/에러 위험/보안/규칙 일관성)

## 실행 원칙
- 한 번에 하나의 항목만 수행한다.
- 각 항목 종료 시 이 체크리스트 상태를 즉시 업데이트한다.
- 다음 항목은 사용자 승인 후에만 진행한다.

## 다음 작업(승인 후)
- 없음 (트랙 종료)

## 1번 완료 반영
- 계획서에 `테스트 계약 (v1 확정)` 섹션을 추가해 케이스/검증 포인트를 고정:
  - 공통 fixture 계약(인증/원격 플래그/observer/fake remote)
  - 케이스 매트릭스 7종(`RC_DAILY_*`, `RC_REDEEM_*`) 고정
  - 각 케이스의 기대 이벤트/핵심 assertion(`source`, `reward_id`, `error_code`) 명시
- 범위 제외를 명시:
  - `blocked(unavailable)` analytics 강화는 본 트랙 범위 밖으로 고정
  - 별도 트랙(화이트리스트 확장 포함)으로 분리 원칙 명시

## 2번 완료 반영
- 테스트 fixture 지원 파일 추가:
  - `test/services/engagement/support/remote_analytics_test_fixture.dart`
- 포함 내용:
  - `buildRemoteAnalyticsProviderContainer(...)`:
    auth/remote config/remote service override를 표준화
  - `ScriptableCommunityRewardRemoteService`:
    원격 응답/예외를 시나리오별로 스크립팅 가능한 fake service
  - analytics 캡처 유틸:
    `startCommunityRewardAnalyticsCapture()`,
    `stopCommunityRewardAnalyticsCapture()`,
    `eventsByName(...)`
  - 공통 state/예외 생성 유틸:
    `buildRemoteRewardState(...)`,
    `buildFunctionsException(...)`
- 검증:
  - `flutter analyze test/services/engagement/support/remote_analytics_test_fixture.dart` 통과

## 3번 완료 반영
- 신규 테스트 파일 추가:
  - `test/services/engagement/engagement_store_remote_analytics_test.dart`
- 반영 케이스(`daily claim`, remote):
  - `RC_DAILY_SUCCESS`: 원격 성공 시 success 이벤트 1회 + `source=remote` 검증
  - `RC_DAILY_PRECONDITION`: `failed-precondition` 실패 이벤트 기록 + 예외 미전파 검증
  - `RC_DAILY_EXCEPTION`: 일반 예외 실패 이벤트(`error_code=unknown`) + 예외 전파 검증
- 검증:
  - `flutter analyze test/services/engagement/engagement_store_remote_analytics_test.dart test/services/engagement/support/remote_analytics_test_fixture.dart lib/services/engagement/engagement_store.dart lib/services/analytics/community_reward_analytics.dart` 통과
  - `flutter test test/services/engagement/engagement_store_remote_analytics_test.dart` 통과 (`3 tests`)

## 4번 완료 반영
- 테스트 파일 확장:
  - `test/services/engagement/engagement_store_remote_analytics_test.dart`
- 반영 케이스(`redeem`, remote):
  - `RC_REDEEM_MUSIC_SUCCESS`: 성공 이벤트 1회 + `reward_id=music_pack`, `source=remote`
  - `RC_REDEEM_MUSIC_PRECONDITION`: 실패 이벤트 + `error_code=failed-precondition`, 반환값 `false`
  - `RC_REDEEM_BOOST_SUCCESS`: 성공 이벤트 1회 + `reward_id=routine_boost_7d`
  - `RC_REDEEM_BOOST_PRECONDITION`: 실패 이벤트 + `error_code=failed-precondition`, 반환값 `false`
- 검증:
  - `flutter analyze test/services/engagement/engagement_store_remote_analytics_test.dart test/services/engagement/support/remote_analytics_test_fixture.dart lib/services/engagement/engagement_store.dart lib/services/analytics/community_reward_analytics.dart` 통과
  - `flutter test test/services/engagement/engagement_store_remote_analytics_test.dart` 통과 (`7 tests`)

## 5번 완료 반영
- 분석 실행:
  - `flutter analyze lib/services/analytics/community_reward_analytics.dart lib/services/engagement/engagement_store.dart test/services/engagement/support/remote_analytics_test_fixture.dart test/services/engagement/engagement_store_remote_analytics_test.dart test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart test/services/analytics/community_reward_analytics_test.dart`
  - 결과: `No issues found!`
- 테스트 실행:
  - `flutter test test/services/engagement/engagement_store_remote_analytics_test.dart test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart test/services/analytics/community_reward_analytics_test.dart`
  - 결과: `All tests passed!` (총 17 tests)
- 결론:
  - 신규 원격 analytics 통합 테스트(7) + 기존 engagement/reward/analytics 회귀 테스트(10) 모두 통과

## 6번 완료 반영
- `docs/community_challenges.md` 동기화:
  - Status Snapshot에 remote integration 트랙 진행 상태(`1~6`, self-check pending) 반영
  - Recent verification에 이번 트랙 분석/테스트 결과 추가
  - `Reward Analytics Remote Integration Docs` 섹션 추가
- review 로그 동기화:
  - `docs/review/2026-03-07_reward-analytics-remote-integration_update_log.md` 신규 생성
  - 1~6 단계 진행 이력(계약/fixture/테스트/검증/문서) 기록

## 7번 완료 반영 (셀프체크)
- 누락된 요구사항/기능:
  - 계획서 계약(v1) 기준 케이스 7종(`RC_DAILY_*`, `RC_REDEEM_*`) 모두 구현/검증 완료
  - fixture 정리(2번) + 테스트 추가(3~4번) + 결과 정리(5번) + 문서 동기화(6번)까지 전 항목 반영 완료
- 에러 처리(예외 처리):
  - remote `failed-precondition` 케이스의 실패 이벤트 기록/반환 동작 검증 완료
  - remote 일반 예외 케이스의 실패 이벤트(`error_code=unknown`) + 예외 전파 검증 완료
- 보안/로직 위험:
  - 이벤트 파라미터에 PII 없음(UID/raw message/stack 미기록) 확인
  - `blocked(unavailable)`는 범위 제외로 고정되어 있으며, 별도 트랙 분리 원칙 유지
- 맥락 노트 규칙 일관성:
  - `source=remote` 강제 검증, 이벤트 계약 v1 불변, guardrails 무력화 금지 규칙 준수
  - 문서 일관성 보정: `community_challenges.md` 상태를 `1~7 완료`로 갱신
