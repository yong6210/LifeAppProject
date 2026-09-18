# 서버측 보상 검증 업데이트 로그

## 2026-03-04
- 완료 항목: 체크리스트 1번 (현재 보상 쓰기 경로 인벤토리)
- 반영 문서:
  - `docs/review/2026-03-04_server-reward-validation_inventory.md`
  - `docs/review/2026-03-04_server-reward-validation_checklist.md`
- 핵심 발견:
  - 커뮤니티 보상 핵심 쓰기 경로는 로컬 SharedPreferences 중심
  - Life Buddy 경로는 Cloud Function이 존재하나 로컬 코인 미러링 동기화 경로가 별도로 존재
  - dev fallback의 직접 Firestore 쓰기 경로가 운영 경로와 다름
- 다음 단계:
  - 체크리스트 2번: Rules vs Function 책임 경계 설계

## 2026-03-04 (추가 진행)
- 완료 항목: 체크리스트 2~4번 (설계/계약/Rules 변경안 문서화)
- 반영 문서:
  - `docs/review/2026-03-04_server-reward-validation_context.md`
  - `docs/review/2026-03-04_server-reward-validation_plan.md`
  - `docs/review/2026-03-04_server-reward-validation_checklist.md`
- 핵심 결정:
  - 커뮤니티 보상 쓰기는 Callable Function만 허용
  - `users/{uid}/community_rewards/{document=**}`는 클라이언트 write 차단
  - 멱등성 키(`operations/{idempotencyKey}`)를 서버 트랜잭션에서 강제

## 2026-03-04 (구현)
- 완료 항목: 체크리스트 5번 (구현)
- 코드 반영:
  - `firebase/functions/src/index.ts`
    - `communityGetRewardState`, `communityClaimDailyQuest`, `communityRedeemReward` 추가
  - `firebase/firestore.rules`
    - `users/{uid}/community_rewards/**` write 차단 규칙 추가
  - `lib/services/engagement/community_reward_remote_service.dart` 추가
  - `lib/services/engagement/engagement_store.dart`
  - `lib/services/engagement/reward_store.dart`
  - `lib/features/community/widgets/community_engagement_card.dart`
- 빌드 확인:
  - `npm --prefix firebase/functions run build` 성공

## 2026-03-04 (테스트)
- 완료 항목: 체크리스트 6번 (테스트)
- 추가 테스트:
  - `firebase/functions/test/community_rewards.test.ts`
  - `firebase/functions/test/firestore_community_rewards.rules.test.ts`
- 실행 결과:
  - `npm --prefix firebase/functions test -- --runInBand --testPathPattern='(life_buddy_state|community_rewards)\\.test\\.ts$'`
    - `2 suites`, `21 tests` 통과
  - `firebase emulators:exec --project demo-life-app-rules --only firestore "npm --prefix firebase/functions test -- --runInBand --testPathPattern='firestore_community_rewards\\.rules\\.test\\.ts$'"`
    - `1 suite`, `4 tests` 통과
  - `flutter test test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart test/providers/community_challenges_provider_test.dart test/features/community/community_repository_test.dart test/features/community/community_challenge_model_test.dart`
    - `All tests passed` (`19 tests`)
- 다음 단계:
  - 체크리스트 7번: 문서 최종 동기화 + 셀프체크 보고

## 2026-03-04 (문서 최종 + 셀프체크)
- 완료 항목: 체크리스트 7번 (문서/체크리스트 최종 업데이트 + 셀프체크)
- 문서 반영:
  - `docs/review/2026-03-04_server-reward-validation_checklist.md`
    - 7번 상태를 완료로 갱신
    - 누락/에러/보안/규칙 일관성 셀프체크 결과 추가
  - `docs/community_challenges.md`
    - Reward Policy의 서버측 검증 구현 항목 완료 처리
    - Next Priority를 잔여 백로그(analytics, 멤버 마이그레이션) 기준으로 재정렬
- 결론:
  - 서버측 보상 검증 트랙(1~7) 종료
  - 다음 실행 1순위: 보상 활성화/리딤 analytics 이벤트 구현
