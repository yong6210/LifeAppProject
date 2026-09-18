# 커뮤니티 보상 Analytics 원격 경로 통합 테스트 강화 맥락 노트 (2026-03-07)

Status: Draft (Waiting Approval)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/community_challenges.md`
- `docs/review/2026-03-04_reward-analytics_checklist.md`
- `docs/review/2026-03-07_reward-rollout-guardrails_checklist.md`
- `lib/services/engagement/engagement_store.dart`
- `lib/services/analytics/community_reward_analytics.dart`

## 배경
- reward analytics 트랙은 완료되었지만 검증 축이 로컬 경로 중심이었다.
- 문서상 다음 우선순위 1번은 “reward analytics remote-path integration-test 강화”다.
- rollout guardrails 적용으로 실행 모드가 `remote/local/blocked`로 분기되어,
  원격 경로에서 이벤트 품질을 별도로 검증할 필요가 커졌다.

## 현재 상태 요약
1. 로컬 경로 이벤트 검증은 존재
- `engagement_store_test.dart`에서 로컬 성공/실패 이벤트 확인됨.

2. 원격 경로 이벤트 검증은 공백
- 원격 성공/실패에서 `source=remote` 및 `error_code` 정규화가
  실제 store 실행 경로와 결합된 형태로 충분히 검증되지 않음.

3. 운영 리스크
- 원격 함수 응답/예외 패턴 변경 시 analytics 품질 저하를 CI에서 조기 감지하기 어렵다.

## 고정 규칙
1. 이벤트 계약 v1 불변
- 이벤트명/파라미터 키를 임의 확장/변경하지 않는다.

2. PII 금지
- UID, raw error message, stack 등 식별/민감 정보는 이벤트에 넣지 않는다.

3. source 일관성
- 원격 경로 테스트에서 `source=remote`를 필수 검증한다.

4. guardrails 무력화 금지
- 테스트 보강 과정에서 실행 모드 판정 로직(`remote/local/blocked`)을 완화하지 않는다.

5. 테스트 안정성 우선
- 현재 시각 의존성, 랜덤 의존성을 fixture로 제어해 flaky 테스트를 만들지 않는다.

## 알려진 주의점
- `blocked` 경로에서 사용하는 `'unavailable'` 코드는 현재 analytics 화이트리스트 외 값이다.
  (정규화 시 `unknown` 처리)
- 본 트랙은 “원격 경로 통합 테스트 강화”가 목적이며, 코드 계약 변경은 범위 밖이다.
  계약 확장 필요 시 별도 승인 트랙으로 분리한다.

## 참고 자료
- analytics 계약/정규화:
  - `lib/services/analytics/community_reward_analytics.dart`
- 원격/로컬 분기 및 이벤트 호출:
  - `lib/services/engagement/engagement_store.dart`
- 기존 가드레일 테스트 패턴:
  - `test/services/engagement/reward_rollout_guardrails_test.dart`

## 승인 게이트
- 이 문서는 실행 전 맥락 고정용이다.
- **승인 전에는 체크리스트 1번 구현 단계로 이동하지 않는다.**
