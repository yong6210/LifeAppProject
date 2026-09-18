# 보상 원격 경로 롤아웃 가드레일 체크리스트 (2026-03-07)

Status: Completed (Closed)

- [완료] 1. 플래그 계약 확정 (키/기본값/만료 규칙)
- [완료] 2. Remote Config snapshot/provider 확장
- [완료] 3. `engagement_store`/`reward_store` 판정 로직 가드레일 적용
- [완료] 4. 테스트 추가 (플래그 조합 + 만료 시각 + 회귀)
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
- 계획서 계약 섹션을 `플래그 계약 (v1 확정)`으로 고정
- 키/기본값/만료 규칙을 명시적으로 확정:
  - `community_rewards_remote_enabled` 기본 `true`
  - `community_rewards_local_fallback_enabled` 기본 `false`
  - `community_rewards_fallback_until` 기본 `null`
- 파싱 실패/필드 누락 시 안전 기본값 정책을 고정
- 운영/스테이징/개발 환경별 적용 원칙(만료 시각 필수, 재활성화 제한) 고정

## 2번 완료 반영
- `RemoteConfigSnapshot` 확장:
  - `communityRewardsRemoteEnabled`
  - `communityRewardsLocalFallbackEnabled`
  - `communityRewardsFallbackUntil`
- `remote_config_provider` 파생 provider 추가:
  - `communityRewardRolloutFlagsProvider`
  - 기본값: `remoteEnabled=true`, `localFallbackEnabled=false`
  - `fallbackUntil` 파싱 유틸(`_parseFallbackUntil`) 추가
- 검증:
  - `flutter analyze lib/services/remote_config/remote_config_service.dart lib/providers/remote_config_providers.dart` 통과

## 3번 완료 반영
- `communityRewardRolloutFlagsProvider` 보강:
  - `fallback_until` 파싱 실패 상태(`fallbackUntilParseFailed`)를 분리 저장
  - 파싱 실패 시 `isLocalFallbackAllowedAt(...) == false`로 강제 (안전 기본값)
- `engagement_store` 판정 로직 적용:
  - 실행 모드 `remote/local/blocked` 도입
  - 로그인 사용자 + `remote_enabled=false` + fallback 불가일 때 액션 실패(`unavailable`)로 명확화
  - fallback 허용 시에만 로컬 경로 허용 (`source=local` 유지)
- `reward_store` 판정 로직 적용:
  - 동일 실행 모드 기준으로 원격 동기화 시도 조건 통일
  - 원격 사용 가능 모드에서만 `getRewardState()` 호출
- 검증:
  - `flutter analyze lib/providers/remote_config_providers.dart lib/services/engagement/engagement_store.dart lib/services/engagement/reward_store.dart` 통과

## 4번 완료 반영
- 신규 테스트 파일 추가:
  - `test/services/engagement/reward_rollout_guardrails_test.dart`
- 추가 케이스:
  - 로그인 + 원격 비활성 + fallback 비활성 => 보상 액션 `unavailable` 실패
  - 로그인 + 원격 비활성 + fallback 미래 만료시각 => 로컬 경로 허용
  - 로그인 + invalid `fallback_until` => fallback 차단(`unavailable`)
  - `RewardStore` 원격 활성 시 원격 동기화 수행
  - `RewardStore` fallback 만료 후 원격 미호출(로컬 유지)
  - 비로그인 사용자는 플래그와 무관하게 로컬 경로 유지(회귀)
- 검증:
  - `flutter analyze test/services/engagement/reward_rollout_guardrails_test.dart lib/services/engagement/engagement_store.dart lib/services/engagement/reward_store.dart lib/providers/remote_config_providers.dart` 통과
  - `flutter test test/services/engagement/reward_rollout_guardrails_test.dart` 통과

## 5번 완료 반영
- 분석 실행:
  - `flutter analyze lib/providers/remote_config_providers.dart lib/services/engagement/engagement_store.dart lib/services/engagement/reward_store.dart test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart test/services/engagement/reward_rollout_guardrails_test.dart test/services/analytics/community_reward_analytics_test.dart`
  - 결과: `No issues found!`
- 테스트 실행:
  - `flutter test test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart test/services/engagement/reward_rollout_guardrails_test.dart test/services/analytics/community_reward_analytics_test.dart`
  - 결과: `All tests passed!` (총 16 테스트)
- 결론:
  - 가드레일 추가 이후 기존 engagement/reward/analytics 회귀 없음
  - 플래그 조합/만료 시각/invalid fallback 시나리오 검증 완료

## 6번 완료 반영
- `docs/community_challenges.md` 동기화:
  - Status Snapshot에 rollout guardrails 트랙 완료 반영
  - Reward Policy 체크리스트에 가드레일 완료 항목 추가
  - Next Priority를 남은 백로그 기준으로 재정렬
  - `Reward Rollout Guardrails Docs` 섹션 추가
- review 로그 동기화:
  - `docs/review/2026-03-07_reward-rollout-guardrails_update_log.md` 신규 추가
  - 1~6 단계 이력(설계/구현/테스트/문서 반영) 기록

## 7번 완료 반영 (셀프체크)
- 누락된 요구사항/기능:
  - 계획/맥락/체크리스트 기준 필수 요구(플래그 계약, 만료 규칙, blocked 처리, 테스트, 문서 동기화) 반영 완료
  - 추가 수정: `community_challenges.md`의 rollout guardrails 완료 표기를 `1~7`로 정정
- 에러 처리(예외 처리):
  - 원격 비활성 + fallback 불가 상황을 `FirebaseFunctionsException(code: 'unavailable')`로 명시 처리 유지
  - 관련 테스트로 차단/허용 시나리오 검증 유지
- 보안/로직 위험:
  - PII 추가 수집 없음
  - invalid `fallback_until` 차단 로직 유지(안전 기본값)
  - 잔여 리스크: fallback 코드 경로는 운영 윈도우 종료 후 제거 작업 필요(백로그 3번)
- 맥락 노트 규칙 일관성:
  - 서버 SoT 우선, fallback 기간 제한, 환경별 제어 원칙 준수 확인
  - 체크리스트 상태를 최종 완료(Closed)로 갱신
