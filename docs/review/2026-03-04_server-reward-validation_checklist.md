# 서버측 보상 검증 체크리스트 (2026-03-04)

- [완료] 1. 현재 보상 쓰기 경로 인벤토리 정리 (클라이언트/스토어/DB 필드)
- [완료] 2. 서버 검증 설계 문서 작성 (Rules vs Function 책임 경계)
- [완료] 3. Cloud Function 계약 정의 (입력/출력/오류/멱등성 키)
- [완료] 4. Firestore Rules 변경안 작성 (직접 쓰기 차단 + 허용 경로 명시)
- [완료] 5. 구현 (Cloud Function/Rules/클라이언트 호출 경로 정리)
- [완료] 6. 테스트 (에뮬레이터 규칙 테스트 + 함수 유닛/통합 + 기존 회귀)
- [완료] 7. 문서/체크리스트 최종 업데이트 + 셀프체크 보고

## 6번 완료 반영
- Cloud Function 커뮤니티 보상 테스트 추가:
  - `firebase/functions/test/community_rewards.test.ts`
- Firestore Rules 에뮬레이터 테스트 추가:
  - `firebase/functions/test/firestore_community_rewards.rules.test.ts`
- 함수/룰/클라이언트 회귀 테스트 실행 및 통과 확인

## 검증 근거
- `npm --prefix firebase/functions test -- --runInBand --testPathPattern='(life_buddy_state|community_rewards)\\.test\\.ts$'`
  - 결과: `2 suites`, `21 tests` 통과
- `firebase emulators:exec --project demo-life-app-rules --only firestore "npm --prefix firebase/functions test -- --runInBand --testPathPattern='firestore_community_rewards\\.rules\\.test\\.ts$'"`
  - 결과: `1 suite`, `4 tests` 통과
- `flutter test test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart test/providers/community_challenges_provider_test.dart test/features/community/community_repository_test.dart test/features/community/community_challenge_model_test.dart`
  - 결과: `All tests passed` (`19 tests`)
- `npm --prefix firebase/functions run build`
  - 결과: `tsc` 성공

## 다음 작업
- 서버측 보상 검증 트랙 종료. 다음 백로그는 `analytics 이벤트`와 `멤버 서브컬렉션 마이그레이션`이다.

## 7번 완료 반영
- SSOT 문서 동기화:
  - `docs/community_challenges.md`에서 서버측 검증 구현 항목을 완료로 반영
  - `Next Priority`를 남은 백로그 기준으로 재정렬
- 작업 로그 동기화:
  - `docs/review/2026-03-04_server-reward-validation_update_log.md`에 7번 완료 내역 추가

## 셀프체크 결과
1. 누락된 요구사항/기능
- 확인 결과: 1~7단계 요구사항은 문서/구현/테스트/최종보고까지 충족됨.
- 조치: 체크리스트 최종 상태를 `모두 완료`로 고정.

2. 에러 처리(예외 처리)
- 확인 결과: 함수 경로에서 `invalid-argument`, `failed-precondition`, `not-found`, `unauthenticated` 오류 경로가 테스트로 검증됨.
- 조치: 6번 테스트 근거를 체크리스트/로그에 명시해 추적성 보강.

3. 보안/로직 위험
- 확인 결과: `users/{uid}/community_rewards/**` 클라이언트 직접 쓰기 차단 규칙이 유지되고 Rules 테스트로 검증됨.
- 조치: 문서에 보안 경계(서버 전용 쓰기)를 완료 상태로 명확화.

4. 맥락 노트 규칙 일관성
- 확인 결과: "클라이언트는 의도 전송, 서버가 최종 반영", "Premium entitlement 분리" 규칙이 구현/문서에서 일관됨.
- 조치: `community_challenges.md`의 현재 상태/다음 우선순위를 최신 구조에 맞게 정리.
