# 커뮤니티 보상 Analytics 이벤트 체크리스트 (2026-03-04)

Status: Completed

- [완료] 1. 이벤트 계약 최종 확정 (이벤트명/파라미터/에러코드 화이트리스트)
- [완료] 2. `community_reward_analytics.dart` 헬퍼 추가
- [완료] 3. `engagement_store.dart` 성공/실패 로깅 연결
- [완료] 4. 테스트 추가 (analytics helper + engagement 회귀)
- [완료] 5. 테스트 실행 및 결과 정리
- [완료] 6. 문서 동기화 (`community_challenges.md` + review 로그)
- [완료] 7. 셀프체크 보고 (누락/에러 위험/보안/규칙 일관성)

## 실행 원칙
- 한 번에 하나의 항목만 수행한다.
- 각 항목 종료 시 이 체크리스트 상태를 즉시 업데이트한다.
- 다음 항목은 사용자 승인 후에만 진행한다.

## 다음 작업(승인 후)
- Reward analytics 트랙 종료. 다음은 멤버 서브컬렉션 마이그레이션/롤아웃 가드레일 트랙.

## 1번 완료 반영
- 계획서 계약 섹션을 `이벤트 계약(v1 확정)`으로 고정
- 에러 코드 화이트리스트/PII 금지 규칙 명시
- 실패 이벤트 파라미터 설명을 정규화 코드 기준으로 통일

## 2번 완료 반영
- 신규 파일 추가:
  - `lib/services/analytics/community_reward_analytics.dart`
- 포함 내용:
  - 커뮤니티 보상 이벤트 로깅 메서드(수령/리딤 성공/실패)
  - `source`, `reward_id` enum/매핑
  - 에러 코드 화이트리스트 정규화 함수
- 검증:
  - `flutter analyze lib/services/analytics/community_reward_analytics.dart` 통과

## 3번 완료 반영
- 연동 파일:
  - `lib/services/engagement/engagement_store.dart`
- 반영 내용:
  - `completeDailyQuest()` 성공/실패 이벤트 로깅 연결
  - `redeemMusicPack()` 성공/실패 이벤트 로깅 연결
  - `redeemRoutineBoostWeek()` 성공/실패 이벤트 로깅 연결
  - 로컬 경로 실패(`failed-precondition`)도 동일 스키마로 기록
- 검증:
  - `flutter analyze lib/services/engagement/engagement_store.dart lib/services/analytics/community_reward_analytics.dart` 통과

## 4번 완료 반영
- 신규 테스트 파일:
  - `test/services/analytics/community_reward_analytics_test.dart`
- 확장 테스트 파일:
  - `test/services/engagement/engagement_store_test.dart`
- 추가 범위:
  - analytics helper 이벤트 스키마/에러 정규화 검증
  - 로컬 경로 daily claim 성공 이벤트 로깅 검증
  - 로컬 경로 music pack 리딤 실패 이벤트 로깅 검증
- 비고:
  - 테스트 실행은 5번 항목에서 수행

## 5번 완료 반영
- 실행 테스트:
  - `flutter test test/services/analytics/community_reward_analytics_test.dart test/services/engagement/engagement_store_test.dart`
  - 결과: `All tests passed` (`8 tests`)
- 정적 분석:
  - `flutter analyze lib/services/analytics/community_reward_analytics.dart lib/services/engagement/engagement_store.dart test/services/analytics/community_reward_analytics_test.dart test/services/engagement/engagement_store_test.dart`
  - 결과: `No issues found`

## 6번 완료 반영
- `docs/community_challenges.md` 동기화:
  - Reward analytics 완료 상태 반영
  - 최근 검증 결과 추가
  - Next Priority 재정렬
  - 관련 review 문서 링크 추가
- 리뷰 로그 추가:
  - `docs/review/2026-03-04_reward-analytics_update_log.md` 신규 생성

## 7번 완료 반영 (셀프체크)
1. 누락된 요구사항/기능
- 확인 결과: 계약 고정(1), 헬퍼(2), 로깅 연결(3), 테스트 추가/실행(4~5), 문서 동기화(6)까지 모두 완료.
- 조치: 체크리스트 상태를 `Completed`로 전환.

2. 에러 처리(예외 처리)
- 확인 결과: 실패 이벤트가 `error_code` 화이트리스트 정규화로 수집되며, 로컬/원격 경로 모두 실패 로깅 경로 존재.
- 조치: `community_reward_analytics.dart`에서 문자열 오류 코드도 정규화 처리 유지.

3. 보안/로직 위험
- 확인 결과: 이벤트 파라미터에 UID/원문 오류 메시지/스택 등 PII가 포함되지 않음.
- 잔여 리스크: 원격 경로 전용 이벤트 검증 테스트는 아직 로컬 경로 중심.
- 조치: 잔여 리스크는 다음 트랙 백로그로 분리(통합 테스트 강화).

4. 맥락 노트 규칙 일관성
- 확인 결과: `source(remote|local)` 고정, 성공/실패 분리 기록, Store 단일 로깅 포인트 규칙 준수.
- 조치: SSOT(`community_challenges.md`) 상태/다음 우선순위를 최신화.
