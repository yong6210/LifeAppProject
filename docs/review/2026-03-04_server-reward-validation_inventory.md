# 서버측 보상 검증 인벤토리 (체크리스트 1번)

## 범위
- 커뮤니티 보상과 연결된 현재 "쓰기(write) 경로"를 인벤토리화한다.
- 대상은 클라이언트 로컬 저장소, 서버 함수, Firestore 문서 경로를 포함한다.

## 보상 상태 저장소 맵

### A. Community Engagement 로컬 상태 (SharedPreferences)
- 코드: `lib/services/engagement/engagement_store.dart`
- 키:
  - `engagement_coins`
  - `engagement_daily_date`
  - `engagement_streak_days`
  - `engagement_total_days`
  - `engagement_premium_passes` (레거시 키명, 현재 routine boost pass 의미)

### B. Community Reward 로컬 상태 (SharedPreferences)
- 코드: `lib/services/engagement/reward_store.dart`
- 키:
  - `reward_music_unlocked`
  - `reward_routine_boost_until`
  - `reward_premium_until` (legacy, 마이그레이션 대상)

### C. 서버/원격 상태 (Cloud Function + Firestore)
- 코드: `firebase/functions/src/index.ts`
- 문서:
  - `users/{uid}/decor_inventory/state` (`softCurrency`, `claimedQuests`, `owned`, `lastUnlock`)
- 호출 경로:
  - `claimDailyQuest`
  - `unlockDecorItem`

## 현재 쓰기 경로 인벤토리

1. 커뮤니티 데일리 퀘스트 완료
- 트리거: `CommunityEngagementCard` 버튼
- 호출: `completeDailyQuest()`
- 코드:
  - `lib/features/community/widgets/community_engagement_card.dart:74`
  - `lib/services/engagement/engagement_store.dart:58`
- 기록 대상: SharedPreferences (`engagement_*` 5개 키)
- 권한 주체: 클라이언트
- 특성/리스크:
  - 서버 검증 없음
  - 로컬 시간(`_todayKey`) 기반이라 조작 가능성 존재

2. 상점 구매: 음악팩
- 트리거: 커뮤니티 스토어 구매 버튼
- 호출: `spendCoins(200)` -> `unlockMusicPack()`
- 코드:
  - `lib/features/community/widgets/community_engagement_card.dart:173`
  - `lib/features/community/widgets/community_engagement_card.dart:180`
  - `lib/services/engagement/engagement_store.dart:87`
  - `lib/services/engagement/reward_store.dart:38`
- 기록 대상:
  - `engagement_coins` 감소
  - `reward_music_unlocked = true`
- 권한 주체: 클라이언트
- 특성/리스크:
  - 2단계 로컬 쓰기라 부분 실패 시 불일치 가능(차감 성공/해금 실패)

3. 상점 구매: 루틴 부스트 7일
- 트리거: 커뮤니티 스토어 구매 버튼
- 호출: `consumeRoutineBoostPass()` -> `activateRoutineBoostForDays(7)`
- 코드:
  - `lib/features/community/widgets/community_engagement_card.dart:206`
  - `lib/features/community/widgets/community_engagement_card.dart:209`
  - `lib/services/engagement/engagement_store.dart:104`
  - `lib/services/engagement/reward_store.dart:48`
- 기록 대상:
  - `engagement_premium_passes` 감소
  - `reward_routine_boost_until` 설정
- 권한 주체: 클라이언트
- 특성/리스크:
  - 서버 검증 없음
  - 부분 실패 시 패스 차감/부스트 미활성 불일치 가능

4. Life Buddy 퀘스트 클레임 후 코인 동기화
- 트리거: Life Buddy 퀘스트 클레임
- 호출:
  - 서버: `claimDailyQuest` (Cloud Function)
  - 클라이언트 반영: `setCoins(inventoryCoins)`
- 코드:
  - `firebase/functions/src/index.ts:349`
  - `lib/features/life_buddy/life_buddy_page.dart:635`
  - `lib/features/life_buddy/life_buddy_page.dart:658`
  - `lib/services/engagement/engagement_store.dart:98`
- 기록 대상:
  - 서버: `users/{uid}/decor_inventory/state.softCurrency`, `claimedQuests`
  - 로컬: `engagement_coins`
- 권한 주체:
  - 서버 함수(신뢰 가능)
  - 로컬 미러링(클라이언트)
- 특성/리스크:
  - 보상 소스가 Life Buddy 서버 문맥과 커뮤니티 로컬 문맥으로 분리되어 있음
  - 코인 상태 동기화 타이밍 불일치 가능

5. Life Buddy 장식 해금 후 코인 동기화
- 트리거: 장식 해금
- 호출:
  - 서버: `unlockDecorItem` (Cloud Function)
  - 클라이언트 반영: `setCoins(remainingCoins)`
- 코드:
  - `firebase/functions/src/index.ts:390`
  - `lib/features/life_buddy/life_buddy_page.dart:1014`
  - `lib/features/life_buddy/life_buddy_page.dart:1041`
  - `lib/services/engagement/engagement_store.dart:98`
- 기록 대상:
  - 서버: `users/{uid}/decor_inventory/state.softCurrency`, `owned`, `lastUnlock`
  - 로컬: `engagement_coins`
- 권한 주체:
  - 서버 함수 + 로컬 미러링
- 특성/리스크:
  - 커뮤니티/라이프버디 코인 지갑 경계가 문서로 명확히 고정되어 있지 않음

6. 개발 환경 예외 경로(함수 미배포 fallback)
- 트리거: `claimDailyQuest` 함수 미구현 또는 not-found + dev 프로젝트
- 호출: Firestore 트랜잭션 직접 쓰기
- 코드:
  - `lib/services/life_buddy/life_buddy_remote_service.dart:51`
  - `lib/services/life_buddy/life_buddy_remote_service.dart:61`
  - `lib/services/life_buddy/life_buddy_remote_service.dart:99`
- 기록 대상: `users/{uid}/decor_inventory/state`
- 권한 주체: 클라이언트(개발 fallback)
- 특성/리스크:
  - dev 한정이라도 서버 검증 우회 경로가 존재
  - 운영 경로와 동작 차이 발생 가능

## 현재 규칙/경계 상태 요약
- 커뮤니티 보상 핵심 쓰기(데일리/구매/부스트)는 현재 로컬 SharedPreferences 중심.
- Firestore Rules에는 커뮤니티 보상 전용 서버 검증 경계가 없음.
  - 참조: `firebase/firestore.rules` (`/challenges` 규칙은 멤버 업데이트 허용, 보상 검증 로직 부재)
- 서버 함수는 Life Buddy 코인 흐름에는 존재하나, 커뮤니티 보상 전용 함수는 아직 없음.

## 다음 단계 입력(체크리스트 2번용)
- Rules와 Function의 책임을 아래처럼 분리하는 설계 초안을 작성한다.
1. Function: 보상 계산/차감/지급/멱등성 보장
2. Rules: 함수 외 직접 쓰기 차단, 읽기 범위 최소화
3. Client: 의도(intent) 전송 + 결과 렌더링만 수행
