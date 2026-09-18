# 커뮤니티 보상 Analytics 이벤트 맥락 노트 (2026-03-04)

Status: Completed
Owner: Engineering
Last Updated: 2026-03-04
Related:
- `docs/community_challenges.md`
- `docs/review/2026-03-04_server-reward-validation_checklist.md`
- `lib/services/analytics/analytics_service.dart`
- `lib/services/engagement/engagement_store.dart`

## 왜 이 작업을 하는가
- 서버측 보상 검증 트랙(1~7)이 완료되어, 이제 운영 관점의 가시성 확보가 필요하다.
- 현재는 커뮤니티 보상 행동 데이터가 체계적으로 수집되지 않아,
  "어디서 실패하는지"와 "어떤 보상이 실제 사용되는지"를 판단하기 어렵다.
- 다음 우선순위(analytics 이벤트)를 먼저 완료하면 이후 정책 조정이 근거 기반으로 가능해진다.

## 현재 상태
- Analytics 인프라는 `AnalyticsService`로 중앙화되어 있음.
- Life Buddy는 `LifeBuddyAnalytics` 헬퍼를 통해 도메인 이벤트를 분리 운영 중.
- 커뮤니티 보상은 이벤트 헬퍼가 없고, 성공/실패 추적이 일관되지 않음.

## 고정 규칙
1. 개인정보/민감정보 수집 금지
- UID, 초대코드, free-form 에러 메시지, 문서 경로 등 식별 가능 값은 이벤트에 넣지 않는다.

2. 성공/실패를 분리 기록
- 성공 이벤트와 실패 이벤트를 분리해 리포트 해석 혼선을 줄인다.

3. 결과 확정 후 기록
- 성공 이벤트는 상태 반영이 끝난 뒤 기록한다.
- 실패 이벤트는 사용자 경험을 방해하지 않도록 비차단 경로에서 기록한다.

4. 파라미터 스키마 고정
- 이벤트명/파라미터 키를 문서로 고정하고 임의 확장을 금지한다.

5. Premium entitlement 분리 원칙 유지
- 커뮤니티 보상 이벤트가 앱 구독 Premium entitlement와 혼동되지 않도록
  `reward_id`, `routine_boost_passes` 등 커뮤니티 전용 용어만 사용한다.

## 리스크와 대응
- 리스크: 중복 로깅(화면/스토어 양쪽에서 기록)
  - 대응: Store 계층에 단일 로깅 포인트를 둔다.
- 리스크: 실패 코드 난립
  - 대응: 정규화 함수로 화이트리스트 코드만 기록한다.
- 리스크: 로컬 fallback 경로와 원격 경로 혼선
  - 대응: `source`(`remote`/`local`) 파라미터를 강제한다.

## 참고 자료
- 기존 도메인 이벤트 패턴:
  - `lib/services/analytics/life_buddy_analytics.dart`
- 분석 수집 게이트/동의 처리:
  - `lib/services/analytics/analytics_service.dart`
- 커뮤니티 보상 상태 전이 경로:
  - `lib/services/engagement/engagement_store.dart`

## 승인 게이트
- 이 문서는 실행 전 맥락 고정용이다.
- **승인 전에는 체크리스트 1번 구현 단계로 이동하지 않는다.**
