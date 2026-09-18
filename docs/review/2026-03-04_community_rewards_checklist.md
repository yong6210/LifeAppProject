# 커뮤니티 보상/프리미엄 경로 정리 체크리스트 (2026-03-04)

## 진행 상태
- [완료] 1. 위젯 타겟/채널 검증/보수 + 폴백
- [완료] 2. `UserProfile/ChallengeMember` 스키마 확장 + 하위호환
- [완료] 3. 커뮤니티 보상 프리미엄 상태 판정 경로 정리
- [완료] 4. 관련 테스트/문서 업데이트
- [완료] 5. TODO/문서 상태 업데이트
- [완료] 5-1. 문서 정합성 보강(상태 스냅샷/근거/다음 우선순위 명시)

## 이번 단계(5번) 반영 내용
- `docs/community_challenges.md`의 Reward Policy 체크리스트를 실제 구현/검증 상태로 업데이트
- 레거시 키 마이그레이션, 테스트 추가, 로컬라이징 정책 반영 여부를 완료 항목으로 기록
- 남은 백로그(서버 검증, 분석 이벤트)를 대기 항목으로 유지

## 검증 근거
- 문서 상태 반영:
  `docs/community_challenges.md` (Reward Policy, Next Priority, Status Snapshot)
- 분석/테스트 상태:
  - `dart analyze` (reward/engagement/community reward 관련 파일)
  - `flutter test test/services/engagement/engagement_store_test.dart test/services/engagement/reward_store_test.dart`
  - `flutter test test/features/community/community_challenge_model_test.dart test/features/community/community_repository_test.dart test/providers/community_challenges_provider_test.dart`
- 본 단계는 문서 정합성 갱신 작업이므로 테스트 재실행은 생략

## 남은 백로그(다음 우선순위)
1. 보상 원격 경로 롤아웃 가드레일(플래그/fallback 제거 윈도우) 추가
2. 보상 analytics 원격 경로 통합 테스트 강화
3. 멤버 서브컬렉션 백필 이후 legacy `members` array 의존 제거
