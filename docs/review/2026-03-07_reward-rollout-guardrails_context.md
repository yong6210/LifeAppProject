# 보상 원격 경로 롤아웃 가드레일 맥락 노트 (2026-03-07)

Status: Draft (Waiting Approval)
Owner: Engineering
Last Updated: 2026-03-07
Related:
- `docs/community_challenges.md`
- `docs/review/2026-03-04_server-reward-validation_checklist.md`
- `docs/review/2026-03-04_reward-analytics_checklist.md`
- `lib/services/engagement/engagement_store.dart`
- `lib/services/engagement/reward_store.dart`

## 배경
- 서버 검증 트랙과 보상 analytics 트랙은 완료되었다.
- 현재 보상 경로는 로그인 여부 중심으로 원격 사용을 판정하며,
  운영 제어용 플래그/만료 윈도우가 없다.
- `docs/community_challenges.md`의 다음 우선순위 1번은
  "rollout guardrails (feature flag + fallback removal window)"이다.

## 현재 상태 요약
1. 원격 경로 사용 조건이 단순함
- `engagement_store`, `reward_store` 모두 로그인 사용자면 원격 경로를 시도.
- 원격 장애/미배포 상황을 운영 플래그로 통제할 수 없다.

2. fallback 정책이 명시적으로 고정되지 않음
- 일부 경로는 로컬 fallback이 암묵적으로 가능하고,
  fallback 종료 시점이 문서/코드에 고정되지 않았다.

3. 운영 리스크
- 대규모 장애 시 즉시 롤백 스위치가 없다.
- 반대로 fallback을 오래 유지하면 서버 SoT 원칙이 약해질 수 있다.

## 고정 규칙
1. 서버 SoT 원칙 유지
- 정상 운영 시 보상 상태 확정은 서버 경로를 우선한다.

2. fallback은 기간 제한
- fallback은 임시 대응책이며 만료 시점이 지나면 자동 비활성화되어야 한다.

3. PII 비수집
- 가드레일 관련 telemetry/로그에도 UID, raw 에러 메시지 등 식별정보를 넣지 않는다.

4. 환경별 제어 가능
- 운영/스테이징/개발 환경에서 동일 코드로 플래그 기반 제어가 가능해야 한다.

## 설계 제약
- 기존 사용자 로컬 상태(SharedPreferences) 하위호환 유지 필요
- Remote Config fetch 실패 시 안전한 기본값 필요
- 기존 테스트 자산(engagement/reward/analytics)과 충돌 없이 확장해야 함

## 참고 구현 패턴
- Remote Config snapshot/provider:
  - `lib/services/remote_config/remote_config_service.dart`
  - `lib/providers/remote_config_providers.dart`
- 기존 fallback 가드레일 참고:
  - `lib/services/life_buddy/life_buddy_remote_service.dart` (`_shouldUseFallback`)

## 승인 게이트
- 이 문서는 실행 전 맥락 고정용이다.
- **승인 전에는 체크리스트 1번 구현 단계로 이동하지 않는다.**
